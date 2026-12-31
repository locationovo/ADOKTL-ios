#!/usr/bin/env python3
import argparse
import json
import pathlib
import re
import shutil
import subprocess
import sys
from typing import Dict, List, Optional, Set, Tuple


def parse_semver(raw: Optional[str]):
    if not raw:
        return None
    m = re.search(r"v?(\d+)\.(\d+)\.(\d+)(?:[-+]([0-9A-Za-z.-]+))?", raw.strip())
    if not m:
        return None
    major, minor, patch = int(m.group(1)), int(m.group(2)), int(m.group(3))
    pre = m.group(4)
    pre_key = (1, ()) if pre is None else (0, tuple(int(x) if x.isdigit() else x for x in pre.split(".")))
    return (major, minor, patch, pre_key)


def detect_upstream_version(upstream_dir: pathlib.Path, explicit_tag: Optional[str]):
    if explicit_tag:
        return explicit_tag.strip()
    try:
        out = subprocess.check_output(
            ["git", "-C", str(upstream_dir), "describe", "--tags", "--always"],
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        return out or None
    except Exception:
        return None


def is_in_tag_range(current_ref: Optional[str], min_tag: Optional[str], max_tag: Optional[str]) -> Tuple[bool, str]:
    if not min_tag and not max_tag:
        return True, "unbounded"
    cur_v = parse_semver(current_ref)
    min_v = parse_semver(min_tag)
    max_v = parse_semver(max_tag)
    if cur_v is None:
        return False, f"cannot parse current ref '{current_ref}' as semver for range [{min_tag or '*'}, {max_tag or '*'}]"
    if min_v is not None and cur_v < min_v:
        return False, f"current '{current_ref}' < min_tag '{min_tag}'"
    if max_v is not None and cur_v > max_v:
        return False, f"current '{current_ref}' > max_tag '{max_tag}'"
    return True, f"matched range [{min_tag or '*'}, {max_tag or '*'}]"


def find_block_body_span(text: str, header_pattern: str):
    m = re.search(header_pattern, text, re.MULTILINE)
    if not m:
        return None
    open_idx = text.find("{", m.end() - 1)
    if open_idx == -1:
        return None
    depth = 0
    in_str = None
    escape = False
    for i in range(open_idx, len(text)):
        ch = text[i]
        if escape:
            escape = False
            continue
        if ch == "\\":
            escape = True
            continue
        if in_str:
            if ch == in_str:
                in_str = None
            continue
        if ch in ('"', "'"):
            if text[i : i + 3] == ch * 3:
                in_str = ch * 3
            else:
                in_str = ch
            continue
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return (open_idx + 1, i)
    raise RuntimeError(f"Unclosed brace block for pattern: {header_pattern}")


def insert_into_block(text: str, header_pattern: str, insertion: str) -> str:
    span = find_block_body_span(text, header_pattern)
    if not span:
        raise RuntimeError(f"Could not match block: {header_pattern}")
    _, end = span
    prefix = "" if text[end - 1 : end] == "\n" else "\n"
    suffix = "" if insertion.endswith("\n") else "\n"
    return text[:end] + prefix + insertion + suffix + text[end:]


def run_overlay_sync(repo_root: pathlib.Path, upstream_dir: pathlib.Path, patch: Dict) -> None:
    expect_re = re.compile(r"\bexpect\s+(?:object|class|interface|fun|val|var)\s+([A-Za-z_][A-Za-z0-9_]*)")
    actual_re = re.compile(r"\bactual\s+(?:object|class|interface|fun|val|var)\s+([A-Za-z_][A-Za-z0-9_]*)")

    for module in patch.get("modules", []):
        src_root = repo_root / "overlays" / f"{module}-iosMain"
        dst_root = upstream_dir / module / "src" / "iosMain"
        common_root = upstream_dir / module / "src" / "commonMain"

        expected_syms = set()
        if common_root.is_dir():
            for kt in common_root.rglob("*.kt"):
                expected_syms.update(expect_re.findall(kt.read_text(encoding="utf-8", errors="ignore")))

        provided_syms = set()
        if not src_root.is_dir():
            print(f"::warning::[{patch['id']}] overlay dir missing for module '{module}': {src_root}")
        else:
            for src_file in sorted(src_root.rglob("*")):
                if not src_file.is_file():
                    continue
                if src_file.suffix == ".kt":
                    provided_syms.update(actual_re.findall(src_file.read_text(encoding="utf-8", errors="ignore")))
                rel = src_file.relative_to(src_root)
                dst_file = dst_root / rel
                dst_file.parent.mkdir(parents=True, exist_ok=True)
                if not dst_file.exists():
                    shutil.copy2(src_file, dst_file)
                    print(f"[{module}] + {rel}")
                elif src_file.read_bytes() != dst_file.read_bytes():
                    shutil.copy2(src_file, dst_file)
                    print(f"[{module}] ~ {rel}")
                else:
                    print(f"[{module}] = {rel}")

        missing = sorted(expected_syms - provided_syms)
        if missing:
            print(f"::warning::[{patch['id']}][{module}] missing actual for commonMain expect symbols: {', '.join(missing)}")


def run_gradle_ios_targets(upstream_dir: pathlib.Path, patch: Dict) -> None:
    for mod in patch.get("modules", []):
        gf = upstream_dir / mod / "build.gradle.kts"
        if not gf.is_file():
            print(f"::warning::[{patch['id']}][{mod}] build.gradle.kts not found: {gf}")
            continue

        text = gf.read_text(encoding="utf-8")
        orig = text

        if not re.search(r"\biosArm64\s*\(", text):
            if find_block_body_span(text, r"^\s*kotlin\s*\{") is None:
                print(f"::warning::[{patch['id']}][{mod}] no 'kotlin {{' block matched in {gf}")
            else:
                text = insert_into_block(text, r"^\s*kotlin\s*\{", "    iosArm64()")

        if not re.search(r"\bval\s+iosMain\b", text):
            if find_block_body_span(text, r"^\s*sourceSets\s*\{") is None:
                print(f"::warning::[{patch['id']}][{mod}] no 'sourceSets {{' block matched in {gf}")
            else:
                ios_ss = (
                    "        val iosMain by creating {\n"
                    "            dependsOn(commonMain)\n"
                    "        }"
                )
                text = insert_into_block(text, r"^\s*sourceSets\s*\{", ios_ss)

        hook = (
            "    sourceSets.configureEach {\n"
            "        if (name == \"iosArm64Main\") {\n"
            "            dependsOn(sourceSets.getByName(\"iosMain\"))\n"
            "        }\n"
            "    }"
        )
        if "iosArm64Main" not in text and find_block_body_span(text, r"^\s*kotlin\s*\{") is not None:
            text = insert_into_block(text, r"^\s*kotlin\s*\{", hook)

        if text != orig:
            gf.write_text(text, encoding="utf-8")
            print(f"[{patch['id']}][{mod}] patched {gf}")
        else:
            print(f"[{patch['id']}][{mod}] unchanged {gf}")


def run_gradle_export_ui_framework(upstream_dir: pathlib.Path, patch: Dict) -> None:
    mod = patch.get("module", "ui")
    base_name = patch.get("base_name", "ADOKTL")
    exports = patch.get("exports", [":core", ":render"])

    gf = upstream_dir / mod / "build.gradle.kts"
    if not gf.is_file():
        print(f"::warning::[{patch['id']}][{mod}] build.gradle.kts not found: {gf}")
        return

    text = gf.read_text(encoding="utf-8")
    orig = text

    ios_main_span = find_block_body_span(text, r"\bval\s+iosMain\b[^\n{]*\{")
    if ios_main_span is None:
        print(f"::warning::[{patch['id']}][{mod}] no 'val iosMain' block matched in {gf}")
    else:
        body = text[ios_main_span[0] : ios_main_span[1]]
        deps_to_add = []
        for dep in exports:
            token = f'project("{dep}")'
            if token not in body:
                deps_to_add.append(f"                    api({token})")
        if deps_to_add:
            dep_block = "                dependencies {\n" + "\n".join(deps_to_add) + "\n                }"
            text = insert_into_block(text, r"\bval\s+iosMain\b[^\n{]*\{", dep_block)

    if "binaries.framework" not in text:
        if find_block_body_span(text, r"^\s*kotlin\s*\{") is None:
            print(f"::warning::[{patch['id']}][{mod}] no 'kotlin {{' block matched for framework export in {gf}")
        else:
            export_lines = "\n".join(f'                export(project("{dep}"))' for dep in exports)
            fw_block = (
                "    targets.withType<org.jetbrains.kotlin.gradle.plugin.mpp.KotlinNativeTarget> {\n"
                '        if (konanTarget.name == "ios_arm64") {\n'
                "            binaries.framework {\n"
                f'                baseName = "{base_name}"\n'
                "                isStatic = false\n"
                f"{export_lines}\n"
                "            }\n"
                "        }\n"
                "    }"
            )
            text = insert_into_block(text, r"^\s*kotlin\s*\{", fw_block)
    else:
        fb = find_block_body_span(text, r"\bbinaries\.framework\s*\{")
        if fb is None:
            print(f"::warning::[{patch['id']}][{mod}] 'binaries.framework' found but block span could not be matched in {gf}")
        else:
            body = text[fb[0] : fb[1]]
            missing_exports = [f'                export(project("{dep}"))' for dep in exports if f'project("{dep}")' not in body]
            if missing_exports:
                text = insert_into_block(text, r"\bbinaries\.framework\s*\{", "\n".join(missing_exports))

    if text != orig:
        gf.write_text(text, encoding="utf-8")
        print(f"[{patch['id']}][{mod}] patched framework export in {gf}")
    else:
        print(f"[{patch['id']}][{mod}] framework export already present in {gf}")



def _skip_balanced(text: str, start: int, open_ch: str, close_ch: str) -> int:
    n = len(text)
    if start >= n or text[start] != open_ch:
        return start
    depth = 0
    in_str = None
    esc = False
    i = start
    while i < n:
        ch = text[i]
        if esc:
            esc = False
        elif ch == "\\":
            esc = True
        elif in_str:
            if ch == in_str:
                in_str = None
        elif ch in ('"', "'"):
            in_str = ch * 3 if text[i : i + 3] == ch * 3 else ch
        elif ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return n


def _strip_thread_calls(text: str) -> str:
    import re
    out = []
    i = 0
    n = len(text)
    # Match optional assignment + Thread followed by '(' or '{'
    thread_kw = re.compile(r"(?:(?:val|var)\s+\w+\s*=\s*)?\bThread\b(?=\s*[({])")

    while i < n:
        m = thread_kw.search(text, i)
        if not m:
            out.append(text[i:])
            break
        out.append(text[i : m.start()])
        idx = m.end()

        while idx < n and text[idx].isspace():
            idx += 1
        if idx < n and text[idx] == "(":
            idx = _skip_balanced(text, idx, "(", ")")
            while idx < n and text[idx].isspace():
                idx += 1
            if idx < n and text[idx] == "{":
                idx = _skip_balanced(text, idx, "{", "}")
        elif idx < n and text[idx] == "{":
            idx = _skip_balanced(text, idx, "{", "}")

        while True:
            tail = re.match(r"\s*\.apply\s*\{", text[idx:])
            if tail:
                idx = _skip_balanced(text, idx + tail.end() - 1, "{", "}")
                continue
            st = re.match(r"\s*\.start\s*\(\s*\)", text[idx:])
            if st:
                idx += st.end()
                continue
            break

        out.append("/* KMP: stripped JVM Thread */")
        i = idx

    return "".join(out)


def run_ui_common_kmp_compat(upstream_dir: pathlib.Path, patch: Dict) -> None:
    import re
    ui_common = upstream_dir / "ui" / "src" / "commonMain" / "kotlin"
    if not ui_common.is_dir():
        print(f"::warning::[{patch['id']}] ui commonMain dir not found: {ui_common}")
        return

    for kt in sorted(ui_common.rglob("*.kt")):
        text = kt.read_text(encoding="utf-8")
        orig = text

        text = re.sub(r"^\s*import\s+(?:java\.|kotlin\.concurrent\.AtomicBoolean).*\n", "", text, flags=re.MULTILINE)
        text = text.replace("java.util.concurrent.atomic.AtomicBoolean", "Boolean")
        text = re.sub(r"\bAtomicBoolean\s*\(\s*(true|false)\s*\)", r"\1", text)
        text = re.sub(r"\bAtomicBoolean\s*\(", "(", text)
        text = re.sub(
            r"try\s*\{\s*Thread\.sleep\([^)]*\)\s*\}\s*catch\s*\([^)]*InterruptedException[^)]*\)\s*\{[^}]*\}",
            "",
            text,
        )
        text = re.sub(r"catch\s*\([^)]*InterruptedException[^)]*\)\s*\{[^}]*\}", "", text)
        text = _strip_thread_calls(text)
        text = re.sub(r"(\S+)\.groups\[(\d+)\](?!\s*!=\s*null)", r"(\1.groups[\2] != null)", text)
        # Fix AtomicBoolean.get() after AtomicBoolean -> Boolean rewrite
        text = re.sub(r"\b([A-Za-z_][A-Za-z0-9_]*)\.get\(\)", r"\1", text)
        # Fix StringBuilder.set(index, value) -> sb[index] = value for KMP
        text = re.sub(r"\b([A-Za-z_][A-Za-z0-9_]*)\.set\(\s*([^,()]+?)\s*,\s*([^()]+?)\s*\)", r"\1[\2] = \3", text)


        if text != orig:
            kt.write_text(text, encoding="utf-8")
            print(f"[{patch['id']}] patched {kt.relative_to(upstream_dir)}")



def _ensure_gradle_jvmargs(upstream_dir: pathlib.Path) -> None:
    target = upstream_dir / "gradle.properties"
    desired = "-Xmx5g -XX:MaxMetaspaceSize=1g -XX:+UseG1GC"
    if target.is_file():
        lines = target.read_text(encoding="utf-8").splitlines()
    else:
        lines = []
    replaced = False
    out = []
    for line in lines:
        if line.strip().startswith("org.gradle.jvmargs="):
            out.append(f"org.gradle.jvmargs={desired}")
            replaced = True
        else:
            out.append(line)
    if not replaced:
        out.append(f"org.gradle.jvmargs={desired}")
    target.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")

def main() -> int:
    parser = argparse.ArgumentParser(description="Apply matched upstream patches with tag/version range guards.")
    parser.add_argument("--upstream", required=True, help="Path to upstream checkout directory")
    parser.add_argument("--manifest", default="patches/manifest.json", help="Path to patch manifest JSON")
    parser.add_argument("--upstream-ref", default="", help="Optional explicit upstream tag/ref/version")
    args = parser.parse_args()

    repo_root = pathlib.Path(__file__).resolve().parent.parent
    upstream_dir = pathlib.Path(args.upstream).resolve()
    manifest_path = (repo_root / args.manifest) if not pathlib.Path(args.manifest).is_absolute() else pathlib.Path(args.manifest)

    if not upstream_dir.is_dir():
        print(f"::warning::Upstream directory not found: {upstream_dir}")
        return 1
    if not manifest_path.is_file():
        print(f"::warning::Manifest file not found: {manifest_path}")
        return 1

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    _ensure_gradle_jvmargs(upstream_dir)
    ref_label = detect_upstream_version(upstream_dir, args.upstream_ref)
    print(f"Upstream ref: {ref_label or '<unknown>'}")

    for patch in manifest.get("patches", []):
        pid = patch["id"]
        in_range, reason = is_in_tag_range(ref_label, patch.get("min_tag"), patch.get("max_tag"))
        if not in_range:
            print(f"::notice::Skip patch '{pid}': {reason}")
            continue

        ptype = patch["type"]
        try:
            if ptype == "overlay_sync":
                run_overlay_sync(repo_root, upstream_dir, patch)
            elif ptype == "gradle_ios_targets":
                run_gradle_ios_targets(upstream_dir, patch)
            elif ptype == "gradle_export_ui_framework":
                run_gradle_export_ui_framework(upstream_dir, patch)
            elif ptype == "ui_common_kmp_compat":
                run_ui_common_kmp_compat(upstream_dir, patch)
            else:
                print(f"::warning::Unknown patch type '{ptype}' for '{pid}'")
        except Exception as exc:
            msg = f"[{pid}] failed: {exc}"
            if patch.get("required", False):
                print(f"::error::{msg}")
                return 1
            print(f"::warning::{msg}")

    return 0


if __name__ == "__main__":
    sys.exit(main())

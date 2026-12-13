#!/usr/bin/env python3
"""يحوّل webui/index.html لـ src/webui.h عشان تتبني جوه الـ firmware.
شغّله بعد أي تعديل في الصفحة:  python3 scripts/embed_webui.py
"""
import pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent
html = (root / "webui" / "index.html").read_text(encoding="utf-8")
# تصغير بسيط: شيل المسافات في أول السطور
html = "\n".join(line.strip() for line in html.splitlines() if line.strip())
assert ")rawliteral" not in html
out = (
    "// ملف متولد تلقائي من webui/index.html - متعدلوش بإيدك\n"
    "#pragma once\n#include <Arduino.h>\n"
    'const char INDEX_HTML[] PROGMEM = R"rawliteral(' + html + ')rawliteral";\n'
)
(root / "src" / "webui.h").write_text(out, encoding="utf-8")
print(f"src/webui.h written ({len(html.encode('utf-8'))} bytes)")

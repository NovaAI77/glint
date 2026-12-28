"""Run after exporting the Web preset to play/index.html.

Names the game data after its contents, so browsers never reuse an old copy, and
makes the page look for a newer version each time it opens.
"""
import hashlib, pathlib

play = pathlib.Path(__file__).resolve().parent.parent / "play"
data = (play / "index.pck").read_bytes()
build = hashlib.sha256(data).hexdigest()[:10]
for old in play.glob("glint-*.pck"):
    old.unlink()
name = f"glint-{build}.pck"
(play / "index.pck").rename(play / name)
(play / "version.txt").write_text(build)

page = (play / "index.html").read_text(encoding="utf-8")
assert page.count('"index.pck":') == 1 and page.count('"executable":"index"') == 1
page = page.replace('"index.pck":', f'"{name}":').replace('"executable":"index"', f'"executable":"index","mainPack":"{name}"')
check = f"""<script>
(async () => {{
	try {{
		const r = await fetch('version.txt?' + Date.now(), {{ cache: 'no-store' }});
		const v = r.ok ? (await r.text()).trim() : '';
		if (/^[0-9a-f]{{10}}$/.test(v) && v !== '{build}' && !location.search.includes(v)) location.replace('./?v=' + v);
	}} catch (e) {{}}
}})();
</script>"""
page = page.replace("</head>", check + "\n\t</head>", 1)
(play / "index.html").write_text(page, encoding="utf-8")
print("web build", build)

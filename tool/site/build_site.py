"""Makes the two web pages that the stores ask for, in build/site.

    python tool/site/build_site.py

The privacy policy is the same text that the app shows. Nothing is published.
"""

import html
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
body {{ margin: 0 auto; max-width: 42rem; padding: 2rem 1.25rem 4rem; background: #000;
  color: #f5f1e8; font: 1.05rem/1.6 Georgia, serif; }}
h1 {{ font-weight: 500; line-height: 1.2; }}
h2 {{ margin-top: 2rem; font-size: 1.15rem; color: #f2b544; }}
</style>
{body}
</html>
"""

DELETE = """# Delete your Bible Waves account

## In the app

Open Bible Waves, tap the round button at the top right of Home, then your name, then Delete account. The account is deleted at once.

## Without the app

Write to bible@openwaves.ai from the email address of your account and ask us to delete it. We do so within 30 days.

## What is deleted

Your account, with your email address and your name. We keep nothing of it. Your highlights, bookmarks, notes and reading history were never sent to us: they are on your device, and go when you remove the app.
"""


def page(text):
    parts = text.replace('\r\n', '\n').strip().split('\n\n')
    title = parts[0].removeprefix('# ')
    body = []
    for part in parts:
        level = 'h1' if part.startswith('# ') else 'h2' if part.startswith('## ') else 'p'
        body.append(f'<{level}>{html.escape(part.lstrip("# "))}</{level}>')
    return PAGE.format(title=html.escape(title), body='\n'.join(body))


def main():
    out = ROOT / 'build/site'
    out.mkdir(parents=True, exist_ok=True)
    policy = (ROOT / 'assets/content/privacy.md').read_text(encoding='utf-8')
    for name, text in (('privacy', policy), ('delete-account', DELETE)):
        (out / f'{name}.html').write_text(page(text), encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()

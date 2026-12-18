---
name: rockery-wiki
description: "Maintain the LLM wiki of the Rockery vault (Karpathy pattern): ingest a source into interlinked wiki pages, answer questions from the wiki, lint it. Use whenever the user says \"ingest\", \"add this to the wiki\", \"wiki query\", \"what does the wiki say about\", \"lint the wiki\", \"update the wiki\", or hands over an article, paper, transcript, or notes to be absorbed into long-term knowledge. Do NOT use for daily notes, topics, ideas, projects, or tasks: those have their own skills."
license: MIT
metadata:
  author: Jorge Thomas
---

Rockery has two wikis with the same pattern and different visibility. The LLM owns the wiki pages; the human curates sources and asks questions.

| Wiki    | Path                   | Published | Raw sources                          |
| ------- | ---------------------- | --------- | ------------------------------------ |
| Public  | `content/wiki/`        | Yes       | `content/private/raw/` (always)      |
| Private | `content/private/wiki/` | Never     | `content/private/raw/` (always)      |

Raw sources are immutable: read them, never edit them. They always live under `content/private/raw/` (git-ignored) because clippings may be copyrighted or sensitive. Create the folder on first use, with no `.gitkeep`.

## Choosing the wiki (every ingest)

1. Default to **private** if unsure.
2. Public only if the knowledge is general and contains no company, client, person, or internal project names, credentials, or anything from private notes.
3. One source can feed both: a sanitized page in the public wiki and a detailed page in the private one.
4. State the chosen wiki before writing.

## Hard rules

- **Public pages never link to, quote, or name anything under `content/private/`**. Private pages may link to public ones.
- Public `log.md` and `index.md` never mention private sources or pages.
- Sanitize with placeholders ("Client A", "Program X", "Collaborator A").
- Content in English, folders and filenames lowercase with hyphens.

## Layout (per wiki)

- `index.md`: catalog of every page, one line each (`[[link]]: summary`), grouped by category. Read it first on every query.
- `log.md`: append-only, newest at the bottom, each entry starts with `## [YYYY-MM-DD] ingest|query|lint | <title>` so `grep "^## \["` works.
- Pages: `entities/` (people, tools, products), `concepts/`, `sources/` (one summary per ingested source), `synthesis/` (comparisons, filed answers).

Page frontmatter:

```yaml
---
title: <Page Name>
date: <YYYY-MM-DD>
updated: <YYYY-MM-DD>
tags:
  - <plural-tag>
sources:
  - <source filename or URL>
---
```

Use `[[wikilinks]]` on first mention of every entity or concept. Third person, factual, no emojis, no em dashes. Mark contradictions with `> [!warning]`.

## Ingest

1. Read the source from `content/private/raw/` (or have the user drop it there). Discuss key takeaways briefly.
2. Choose the wiki.
3. Write `sources/<slug>.md` with the summary.
4. Update or create the related entity and concept pages (typically 5-15), noting where the new source agrees with or contradicts them.
5. Update `index.md`. Append to `log.md`.

## Query

1. Read `index.md`, then the relevant pages. Search both wikis; label private-derived facts as such only in private answers.
2. Answer with `[[citations]]` to pages.
3. If the answer is reusable, offer to file it under `synthesis/`.

## Lint

Report, then fix with approval: contradictions, stale claims superseded by newer sources, orphan pages, concepts mentioned but without a page, missing cross-links, gaps worth a new source. Also run this leak check on the public wiki and fix any hit:

```bash
rg -n "private/|\[\[private" content/wiki
```

Append a `lint` entry to `log.md`.

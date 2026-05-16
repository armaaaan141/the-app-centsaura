# Centsaura Release Notes — Contributor Guide

---

## Reusable Entry Template

Copy this block and paste it at the **top** of the correct month section in `release-notes.html`. Fill in every placeholder; delete nothing else.

```html
<article class="entry" aria-label="Release entry: [MONTH DAY, YEAR] — [SHORT SLUG]">
  <div class="entry-meta">
    <time datetime="[YYYY-MM-DD]" class="entry-date">[Mon DD]</time>
    <span class="entry-tag tag-[TYPE]">[Type]</span>
  </div>
  <div class="entry-body">
    <h2 class="entry-headline">[Headline — what changed, from the user's point of view]</h2>
    <p class="entry-detail">
      [Sentence 1: what the change is.] [Sentence 2: why it matters or what you'll notice.]
      [Sentence 3 (optional): a specific detail, edge case, or limitation worth knowing.]
    </p>
  </div>
</article>
```

### Tag options

| Tag class   | Label  | Use for                                      |
|-------------|--------|----------------------------------------------|
| `tag-new`   | New    | A feature that didn't exist before           |
| `tag-fix`   | Fix    | A bug, visual glitch, or wrong behaviour     |
| `tag-perf`  | Perf   | Speed, memory, battery, startup improvements |
| `tag-ui`    | UI     | Visual/layout/animation changes              |

### Adding a new month

When you need a new month group, paste this **above** the previous month's section:

```html
<section class="month-section" aria-labelledby="month-[mon-yyyy]">
  <header class="month-header">
    <span class="month-label" id="month-[mon-yyyy]">[Month YYYY]</span>
    <div class="month-rule" aria-hidden="true"></div>
  </header>

  <!-- entries go here -->

</section>
```

Replace `[mon-yyyy]` with a lowercase hyphenated ID, e.g. `jun-2026`.

---

## Style Guide

Release notes on Centsaura are written for the person using the app, not for engineers reviewing a diff. Every entry should pass a single test: if someone read only the headline, would they understand what changed and whether it affects them?

**Tone:** Direct and plain. No hype, no filler. Write the way you'd explain a change to a friend over text — short sentences, no jargon, no passive voice. "App opens faster" is better than "Performance improvements have been implemented."

**Headlines:** State the outcome, not the mechanism. "Vault, Journal, and Settings load only when you visit them" tells you what changed. "Lazy tab initialisation optimised" does not. Lead with what the user experiences.

**Detail sentences:** Two is usually enough; three is the maximum. Sentence one says what changed. Sentence two says what you'll notice or why it matters. A third sentence is only worth writing if there's a meaningful caveat, a specific scenario, or a detail that changes how someone uses the feature.

**What to leave out:** Internal code names, framework names (Family Controls, Vision, UserDefaults), branch names, PR numbers, and anything that requires technical knowledge to interpret. If a change is invisible to users, combine it with a related visible change or skip it. If you genuinely can't describe a change in plain language, it probably doesn't belong in user-facing release notes.

**Grouping:** One entry per distinct user-facing change. Don't bundle three unrelated fixes into one entry — it makes the entry impossible to scan. Don't split a single change into multiple entries just to pad the list.

```text
Prompt 09 (non-english support tickets)
--------------------------------------
Do we have any non-english support tickets ?
```

## Output

**No. All 300 support tickets in `AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS` are in English.**

Unlike reviews, support tickets have no `language` column, so the ticket text itself was checked using plain pattern matching. No AI function was called, so this check costs no Cortex credits.

| Check | Tickets |
|---|---|
| Total | 300 |
| Contain accented or other non-English characters (é, ü, ñ, ¡ …) | 0 |
| Contain common German / French / Spanish words (der, nicht, je, pour, el, muy …) | 0 |
| Contain no common English words (the, and, my, was …) | 0 |

Every ticket contains ordinary English words, and none has foreign characters or words. That is why the earlier AI_CLASSIFY (Prompts 02–03) and AI_SUMMARIZE_AGG (Prompts 05–06) runs on tickets needed no translation step. If tickets in other languages arrive later, the same pattern used for reviews in Prompt 08 would apply: a separate incremental dynamic table with `AI_TRANSLATE`.

## SQL used

### 1. Look for non-English text in the tickets

```sql
SELECT COUNT(*) total,
  COUNT_IF(REGEXP_LIKE(ticket_body, '.*[^\\x00-\\x7F].*')) non_ascii,
  COUNT_IF(REGEXP_LIKE(ticket_body,
    '.*\\b(der|die|das|und|nicht|ich|le|la|les|je|une|pour|el|los|las|una|para|por|muy)\\b.*', 'i')) foreign_words,
  COUNT_IF(NOT REGEXP_LIKE(ticket_body, '.*\\b(the|and|for|my|is|was|to|I)\\b.*', 'i')) no_english_words
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS;
```

Result: `total = 300`, `non_ascii = 0`, `foreign_words = 0`, `no_english_words = 0`.

- `non_ascii`: any character outside plain ASCII, which catches accents and symbols such as é, ü, ñ, ¡ that appear in the German, French and Spanish reviews.
- `foreign_words`: common short words in those three languages. `\b` matches only whole words, so "la" doesn't match inside "flat".
- `no_english_words`: tickets that contain none of the most common English words. A non-English ticket would show up here.

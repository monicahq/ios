# UI Contract: Dashboard person rows

Changes `specs/006-vault-dashboard/contracts/ui.md` for Favourite people and Recently viewed only.

```text
┌ Favourite people                        3 ⌄ ┐
│ (face) Phoebe Buffay                      › │   tap → Phoebe Buffay's page
│ (face) Rachel Green                       › │
├ All favourites (disabled)                 › ┤
┌ Recently viewed                         5 ⌄ ┐
│ (face) Nora Bing                  Today   › │   tap → Nora Bing's page
```

- Each person row is a plain button over its whole width; pressed, it dims as iOS plain buttons do.
- A trailing chevron (`chevron.right`, footnote semibold, `groupedMuted`) is drawn after the "when",
  hidden from VoiceOver. At accessibility sizes it stays on the trailing edge, vertically centred.
- VoiceOver: one element per row, "Phoebe Buffay, button" / "Nora Bing, Today, button". Activating it
  opens the page; Voice Control "Tap Phoebe Buffay" works.
- Timeline and Needs your attention rows: unchanged, inert, no chevron.
- Opening goes through `VaultRoute.onOpenContact(contactID)`; Back returns to the dashboard with its
  scroll position and folds, and the dashboard loads again (copy first, then the instance's answer).

# Data Model: Remove unused settings entries

No stored data changes. The in-memory menu list changes:

| Group | Before | After |
|---|---|---|
| `you` | profile, security, preferences, notifications, logs, export | profile, security, preferences, logs |
| `contacts` | 6 items | unchanged |
| `possessions` | 4 items | unchanged |
| `account` | billing | removed |

Totals: 4 groups and 17 items become 3 groups and 14 items. `SettingsItem`, `SettingsGroup` and
`SettingsPage` keep their shape.

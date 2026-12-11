# Countdown for Ambxst

Countdown adds a card directly below Pomodoro in the top-bar clock popup. It
uses the active Ambxst theme for the card, day badges, and controls.

Click **+** in the lower-right corner and enter a task name. The year, month, and day
fields start at today’s date and can be edited. The earliest due date appears first. Badges count local
calendar days and show **0** from the due date onward. Hover over a day badge and click **×** to remove its task. The list scrolls as it grows, and tasks survive shell restarts.

## Install

Install the `countdown` directory from **Ambxst Settings → Mods**, enable
**Countdown**, and reload the shell. From the repository root, the same steps
are:

```sh
ambxst mods install "$PWD/countdown"
ambxst mods enable mnojz.countdown
ambxst reload
```

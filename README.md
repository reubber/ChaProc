<p align="center">
  <img src="https://wow.zamimg.com/images/wow/icons/large/inv_drink_milk_05.jpg" alt="ChaProc icon" width="64" height="64">
</p>

<h1 align="center">ChaProc</h1>

<p align="center">A <b>WoW: Forever</b> addon for <b>Rogues</b>: an Aion-style proc on the right side of the screen that reminds you to drink <b>Thistle Tea</b> (+100 energy) when your energy runs low.</p>

## How it works

| Target | When the proc appears |
|---|---|
| Enemy player | energy below **5** |
| Hostile mob / NPC | energy below **5** **and** your health below **25%** |

- Once shown, the proc **stays on screen until your energy reaches 28**.
- It stays hidden if you have no Thistle Tea in your bags or the tea is on cooldown.
- **Click the icon** (in combat, with a hostile target) to drink the tea.
- Keybind: *Esc → Options → Keybindings → AddOns → Drink Thistle Tea*.
- Options: *Esc → Options → AddOns → ChaProc*.

## Commands

| Command | What it does |
|---|---|
| `/chaproc help` | list commands |
| `/chaproc options` | open the options panel |
| `/chaproc move` | unlock/lock to drag the proc |
| `/chaproc test` | show/hide the proc for testing |
| `/chaproc energy <n>` | show below n energy (default 5) |
| `/chaproc hideat <n>` | hide when energy reaches n (default 28) |
| `/chaproc wide on\|off` | with secret energy, show while energy < `hideat` |
| `/chaproc pvp on\|off` | proc against players |
| `/chaproc mob on\|off` | proc against mobs |
| `/chaproc hp <n>` | against mobs, only when your health is below n% (default 25) |
| `/chaproc item <id>` | item to use (default 7676, Thistle Tea) |
| `/chaproc click on\|off` | click the icon to drink |
| `/chaproc bag on\|off` | require the tea in your bags |
| `/chaproc sound on\|off` | alert sound |
| `/chaproc scale <0.5-2>` | proc size |
| `/chaproc status` / `reset` / `on` / `off` | diagnostics, defaults, enable, disable |

## WoW: Forever limitations

WoW: Forever uses the Midnight addon restrictions (*secret values*):

- In combat, energy and health may be **secret**. The addon cannot compare those numbers, so it uses curves (`C_CurveUtil` + `UnitPowerPercent`/`UnitHealthPercent`) to drive the proc's transparency. In that mode it cannot remember that the proc was already shown, so with `wide on` it stays visible while energy is below 28.
- The alert sound only plays when the values are readable.
- The clickable icon area is controlled by the game (`[combat,harm,nodead]`) and stays active even while the proc is invisible. Use `/chaproc click off` if you prefer the keybind only.

`/chaproc status` shows whether energy and health are currently secret.

## Manual install

Download the `.zip` from the *Releases* page and extract it to:

```
World of Warcraft\_forever_\Interface\AddOns\ChaProc\
```

## Publishing

See [docs/PUBLISHING.md](docs/PUBLISHING.md) to publish on CurseForge.

## Tests

```
pip install lupa
python tests/harness.py
```

## License

[MIT](LICENSE)

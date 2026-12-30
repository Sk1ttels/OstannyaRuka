# Остання рука
Техаський холдем за столом у похмурій кімнаті: з ботами або друзями. Хто лишився без фішок, той падає.

![Стіл](docs/stil.jpg)

## Завантажити
Готова гра на сторінці [Releases](https://github.com/Sk1ttels/OstannyaRuka/releases/latest):
- **Windows:** розпакуй `OstannyaRuka-windows.zip` і запусти `OstannyaRuka.exe`. Гра без цифрового підпису, тож Windows може перепитати: «Докладніше» → «Однаково запустити».
- **Linux:** розпакуй `OstannyaRuka-linux.tar.gz` і запусти `OstannyaRuka.x86_64`.

Потрібна відеокарта з Vulkan.

## Що є
- 26 персонажів, у кожного свій стиль гри, репліки та звичка, яка видає блеф
- до шести гравців: боти трьох рівнів або друзі в локальній мережі чи через інтернет (UDP 47777)
- карти лежать на столі сорочкою догори: щоб глянути, тримай праву кнопку миші або V
- пояснення, чому виграла саме ця рука, і шпаргалка комбінацій (Tab)
- шанси кожного при олл-іні, п'ять кімнат, 18 досягнень

Керування: F пас, C або пробіл чек чи колл, R рейз, коліщатко міняє суму, T сказати фразу, Esc меню.

![Олл-ін](docs/ollin.jpg)
![Персонажі](docs/personazhi.jpg)

## Для розробки
Godot 4.8. Відкрий теку `game`. Нова версія виходить сама, коли відправити тег: `git tag v1.0.1 && git push origin v1.0.1`.

- `game/scripts/holdem.gd` — правила й боти, без графіки. Блайнди та стартові фішки вгорі файлу
- `room.gd` — меню, мережа (ENet, UDP 47777; пошук у локальній мережі 47778), хід гри; екран вибору персонажів `pick()`
- `table.gd` — 3D-кімната, карти, фішки (`world.gd` — інструменти для неї); `atlas.gd` малює карти (фігури на них — персонажі гри); `overlay.gd` — написи
- `game/shaders/grime.gdshader` — дерево, сукно, тканина, хутро, шпалери; `chip.gdshader` — фішки; `post.gdshader` — фінальна обробка й піксельний режим
- `figure.gd` — персонаж: збирає сітки з `game/chars/`, кліпає, дихає, дивиться на того, чий хід; `studio.gd` — освітлена комірка для екрана вибору; `cast.gd` — список і характери (створюється сам)
- `game/shaders/chara.gdshader` — шкіра, хутро, тканина, метал; `eye.gdshader` — очі
- `sculpt/chars.js` — опис усіх 26 персонажів, `sculpt/sculpt.js` ліпить із нього сітки. Після змін: `sculpt/make.sh [id...]` (потрібен node). Портрети: `godot --path game -- photo ico ids=hare,fox out=game/chars/ico` (id — у `cast.gd`)
- `feats.gd` — досягнення й статистика (зберігаються в `settings.cfg`); кімнати — `ROOMS` у `table.gd`
- звички, що видають блеф: `TELL` у `lines.gd`, рух у `figure.gd` (`fidget`), хто смикається вирішує `slip` у `room.gd`; розгадане лежить у `settings.cfg`
- шанси при відкритих картах: `chances` у `holdem.gd`
- `combos.gd` — шпаргалка комбінацій; пояснення виграшу: `full` і `why` у `holdem.gd`
- `lines.gd` — репліки персонажів, висота голосу та швидкі фрази
- `main.gd`, `ui.gd` — вікно, камера, звук, налаштування, спільні кнопки
- `make_audio.py` — генерує всі звуки: `python3 make_audio.py game/audio`
- Перевірка правил: `godot --headless --path game -s res://scripts/sim_holdem.gd`
- Автотести: `godot --path game -- tplay` (або `table`, `table2`, `look`, `perf`, `choose`, `talk`, `keeps`, `rooms`, `tells`, `peek`, `reasons`); мережа, три копії разом: `-- thost`, `-- tjoin`, `-- tjoin quits`

Незакінчений стіл із ботами зберігається в `user://table.cfg` перед кожною роздачею.

Ранги на картах: Liberation Serif, ліцензія в `game/fonts/LiberationSerif-LICENSE.txt`. Шрифт Handjet, ліцензія OFL (`game/fonts/OFL.txt`). Нуль у файлі шрифту замінено на неперекреслений.

# Записи для окружения и персонажа

Файлы в этом каталоге подготовлены из записей. Монтаж включает нарезку, фильтрацию по частоте, сведение в моно, согласование уровня и короткие затухания на краях. Формат для импорта в Godot — WAV PCM16, 32 кГц. У петли огня переход длиной 250 мс. Исходные наборы в проект не входят.

| Назначение | Запись и автор | Условия |
|---|---|---|
| ice_crack, ice_crack1, ice_crack2, ice_crack_hi, ice_break, ice_lock, ice_chip, ice_release | [Ice - Lake fractures, Vrymaa](https://freesound.org/people/Vrymaa/sounds/737896/) | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| stroke0–3 | [Tiny swimstrokes, giddster](https://freesound.org/people/giddster/sounds/805676/) | CC0 |
| surface | [Water_Paddle_med_001, EpicWizard](https://freesound.org/people/EpicWizard/sounds/316576/) | CC0 |
| embers | [Crackling Flames (loop), NickTayloe](https://freesound.org/people/NickTayloe/sounds/813328/) | CC0 |
| snow0–3 | [Impact Sounds, Kenney](https://kenney.nl/assets/impact-sounds), footstep_snow_000–003 | CC0 |
| plunge, submerge, thaw | [400 Sounds Pack, Chequered Ink](https://ci.itch.io/400-sounds-pack), water_splashing.wav, gurgling.wav, ice_in_water.wav | Использование в играх разрешено, в том числе коммерческое. Нельзя перепродавать или раздавать неизменённые исходники под своим именем. |

Для звуков озера использованы интервалы в секундах от начала записи. Для обычного треска — 7,99–9,12, 9,13–10,68 и 39,82–41,53. Предупреждение — 10,738–11,46. Обрушение — 43,62–46,60. Замерзание — 22,84–24,99. Скол — 4,605–5,25. Освобождение — 11,464–13,37.

Проверка импорта, движения, коллизий и смены состояния без звука из корня проекта

```powershell
godot --audio-driver Dummy --headless --path . --script tools/pilot/water_check.gd
godot --audio-driver Dummy --path . --script tools/pilot/water_route.gd -- "$env:TEMP\BoreaRiver"
```

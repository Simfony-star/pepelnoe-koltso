<p align="center">
  <img src="docs/banner.jpg" alt="Пепельное кольцо / Ashen Ring Banner" width="960" />
</p>

<h1 align="center">Пепельное кольцо / Ashen Ring</h1>

<p align="center">
  <strong>Сатирическая 3D-стратегия в реальном времени (RTS) в руинах Москвы · Satirical 3D Real-Time Strategy in Ruined Moscow</strong>
</p>

<p align="center">
  <a href="https://amvfeed.com/games/pepelnoe-koltso/"><img src="https://img.shields.io/badge/Play%20Now-AMVfeed%20WebGL-5cb8ff?style=for-the-badge" alt="Play on AMVfeed" /></a>
  <a href="https://simfony-star.itch.io/pepelnoe-koltso"><img src="https://img.shields.io/badge/itch.io-WebGL%20%7C%20Win%20%7C%20Linux%20%7C%20macOS-ecad7e?style=for-the-badge" alt="itch.io Storefront" /></a>
  <a href="https://amvfeed.com/games/pepelnoe-koltso/trailer.mp4"><img src="https://img.shields.io/badge/Watch-Trailer%20MP4-ffd166?style=for-the-badge" alt="Watch Trailer" /></a>
  <img src="https://img.shields.io/badge/Godot-4.7.2--stable-478cbf?style=for-the-badge" alt="Godot 4.7.2" />
  <img src="https://img.shields.io/badge/Release-v1.6.23-58e0b0?style=for-the-badge" alt="v1.6.23" />
</p>

<p align="center">
  <img src="docs/teaser.gif" alt="Ashen Ring Gameplay Teaser" width="640" />
</p>

---

## О игре (Русский)

**«Пепельное кольцо»** — классическая 3D-RTS в духе *Command & Conquer / Red Alert*, действие которой разворачивается в разрушенной Москве. В городе не осталось ни Wi-Fi, ни скидок на кофе — две враждующие стороны делят последний литий в руинах столицы, пока за всем этим наблюдает третья сила.

### Ключевые особенности (`v1.6.23`)
- **Переработка диалогов и подачи + откат правок глаз (`v1.6.23`)** — обновлены все сюжетные диалоги кампании (`133` реплики, живые характеры, связка `Z3 -> Z4`, 4 интерактивных выбора ответа), добавлены двухпортретные сцены, кнопки «Назад», «Лог», «Авто», бейджи каналов и умное боевое радио; на 10 брифингах возвращена оригинальная графика без правок зрачков (при сохранении стабилизации роверов/самокатов в `briefing_f7_dawn.ogv`), а WebGL-кэш видео обновлён до `briefing_videos_v6` (`?v=6`).
- **Стабилизация видео брифинга F7 и кэш WebGL `v5` (`v1.6.22`)** — убраны мерцания и исчезновения роверов/самокатов в анимированном ролике `briefing_f7_dawn.ogv`, а локальный WebGL-кэш брифингов обновлён до `briefing_videos_v5` (`?v=5` с очисткой `v4`).
- **Обновлённый 66-секундный 3D CGI-финал (`v1.6.21`)** — финальная катсцена после F7 переснята на Seedance 2.5 с чистым киномонтажом без видео-фейдов, L/J-cut звуком, современной тактической пехотой и удалённым ватермарком (WebGL-кэш сброшен через `?v=2`).
- **Полировка брифингов, кэш WebGL `v4` и озвучка роботов (`v1.6.19–v1.6.20`)** — восстановлены зрачки на 10 сюжетных слайдах кампании и в их анимированных роликах `.ogv` (с обновлением локального WebGL-кэша `briefing_videos_v4`, URL `?v=4` и очисткой `v3`), а всем роботам РКН и роверам добавлены синтезированные роботизированные звуки выключения/КЗ и ЭМИ-искры вместо человеческих криков и крови.
- **Финальный 3D CGI-ролик кампании (`v1.6.18`)** — полноэкранная 72-секундная катсцена разгрома робота Роскомнадзор-тян запускается после победы в миссии **F7 «Красная площадь»** (и доступна для повторного просмотра из досье `F7`), плюс обновлена PBR/Toon-модель меха «БТИ-ЕВА-01» и разведён HUD босса с окном рации в M6.
- **Живые анимированные брифинги (`v1.6.17`)** — все 45 сюжетных сцен кампании оживлены бесшовными зацикленными роликами (`VideoStreamTheora`: вшиты оффлайн для ПК и лениво подгружаются с кэшем для WebGL без утяжеления `.pck`).
- **Единый 2K-ремастер графики кампании (`v1.6.16`)** — все 45 сцен брифингов (`1600×900`) и 12 портретов командиров (`512×512`) перерисованы в едином чётком стиле графического романа.
- **3 игровые фракции** со своими базами, техами, репликами, музыкой и супер-юнитами:
  - **Синдикат Самоката** — мобильные курьеры, квадрокоптеры, стримеры, каршеринг-багги, нейро-артиллерия и титан **«ЕВА-015»**.
  - **Орден Ипотеки** — стойкие защитники ГОСТа, бариста с 900 °C лавандовым рафом, инженеры ЖКХ, крафтовые броневики, 152-мм квитанции и **«Мамонт-ЖЭК»**.
  - **Секретная 3-я фракция** *(открывается после прохождения сюжетной кампании)* — патрульные роверы, лучевые цензоры, брандмауэры, обелиски и свой уникальный набор озвучки и способностей.
- **Сюжетная кампания на 13 миссий** с 11 харизматичными командирами, озвученными/стилизованными брифингами в духе *Advance Wars*, оценкой до 39 звёзд, стелс-спецоперацией в метро («Комсомольская») и двухфазным босс-финалом на Красной площади.
- **10 узнаваемых районов Москвы**: Центр · Зарядье, Патриаршие пруды, Старый Арбат, Москва-Сити (Ночь), Промзона ЗИЛ, Развязка МКАД, ВДНХ · Космос, Останкино (Ночь), МГУ · Воробьёвы горы и Красная площадь (Шторм).
- **Кросс-плей PvP 1×1 онлайн** — быстрый поиск или приватные комнаты по 4-значному коду между браузерами (`amvfeed.com`, `itch.io`) и ПК-версиями (Windows, Linux, macOS).
- **Глобальный онлайн-лидерборд и 12 достижений** — единая таблица рекордов (Сводка дня, Выживание, Кампания, Схватка) на `amvfeed.com` + внутриигровые ачивки с живыми уведомлениями.
- **Ежедневный режим «Сводка дня» (Daily Ops)** — общий для всех игроков ежедневный сценарий по UTC-дате с 6 тактическими мутаторами и отдельным мировым рейтингом дня.
- **«3D-Архив Москвы» (3D Codex)** — интерактивный вращающийся 3D-стенд всех 21 юнитов и 9 построек с характеристиками, а также досье всех 11 командиров кампании.
- **Полная локализация `RU / EN` и PWA** — автоматическое определение языка браузера/ОС с первого кадра загрузки и мгновенное переключение на лету в меню и паузе.

---

## About the Game (English)

**Ashen Ring (`Пепельное кольцо`)** is a satirical 3D real-time strategy game inspired by classic *Command & Conquer / Red Alert*, set across the ruins of Moscow. With Wi-Fi dead and coffee discounts gone, rival generations wage war over the city's last lithium deposits.

### Highlights (`v1.6.23`)
- **Dialogue & UX Overhaul + Original Art Restoration (`v1.6.23`)** — rewrote all 13 mission briefings/epilogues (`133` lines, distinct CO voices, 4 interactive choices), added dual-portrait staging, Back/Log/Auto controls, channel badges, and auto-sizing battle radio; restored pre-pupil original art across 10 briefings while preserving F7 dawn rover/scooter stabilization and bumped WebGL video cache to `briefing_videos_v6` (`?v=6`).
- **F7 Dawn Video Stabilization & WebGL Cache `v5` (`v1.6.22`)** — fixed disappearing/morphing delivery rovers and e-scooters in `briefing_f7_dawn.ogv` and bumped WebGL briefing video cache to `briefing_videos_v5` (`?v=5` with `v4` auto-purge).
- **Upgraded 66s 3D CGI Finale Cutscene (`v1.6.21`)** — rebuilt the F7 campaign finale cinematic on Seedance 2.5 with crisp cinema cuts, L/J-cut audio overlaps, modern tactical infantry, and watermark removal (WebGL cache busted via `?v=2`).
- **Briefing Eyes, WebGL Cache `v4` & Robot Death SFX (`v1.6.19–v1.6.20`)** — restored missing character pupils across 10 campaign briefing scenes and their animated `.ogv` loops (with WebGL cache dir bumped to `briefing_videos_v4`, URL `?v=4`, and `v3` auto-purge), and replaced human death screams/blood on all RKN robots and rovers with synthesized robotic power-down/short-circuit SFX and EMP sparks.
- **72s 3D CGI Campaign Finale Cutscene (`v1.6.18`)** — full-screen dramatic finale cinematic automatically plays upon beating **F7 (Red Square)** (and can be replayed anytime from the completed F7 dossier), plus upgraded multi-material PBR/Toon armor on the M6 boss mech and non-overlapping Boss HUD / Radio layout.
- **Live Animated Briefings (`v1.6.17`)** — all 45 campaign briefing scenes feature seamless looping animated backdrops (`VideoStreamTheora`: bundled offline for Desktop and lazy-streamed with local cache on WebGL with zero `.pck` bloat).
- **Full 2K Campaign Art Remaster (`v1.6.16`)** — all 45 mission briefing scenes (`1600×900`) and 12 CO portraits (`512×512`) unified in crisp bold-ink cel-shaded graphic-novel style.
- **3 Playable Factions** with unique bases, tech trees, barks, adaptive soundtracks, and uber-units:
  - **Scooter Syndicate** — e-scooter couriers, drones, streamers, car-sharing buggies, AI artillery, and the **EVA-015** titan mech.
  - **Order of the Mortgage** — GOST traditionalists, 900 °C lavender-raf baristas, utility engineers, craft-beer armor, 152 mm utility bills, and the **Mammoth-ZHEK** dreadnought.
  - **Secret 3rd Faction** *(unlockable after beating the campaign)* — patrol rovers, censor beams, firewall tanks, heavy obelisks, and dedicated voice lines and superweapons.
- **13-Mission Story Campaign** featuring 11 CO characters, *Advance Wars*-style tactical briefings, 39 collectible stars, a solo metro spec-op stealth mission, and a two-phase Kremlin boss finale.
- **10 Hand-Crafted Moscow Districts** — Zaryadye Center, Patriarch's Ponds, Old Arbat, Moscow-City (Night), ZIL Factory, MKAD Interchange, VDNH Space Pavilion, Ostankino (Night), MSU Sparrow Hills, and Red Square (Storm).
- **Cross-Play 1v1 Online PvP** — quick match or 4-character room codes across WebGL (`amvfeed.com` & `itch.io`) and native Windows / Linux / macOS builds.
- **Global Online Leaderboard & 12 Achievements** — unified cross-platform rankings (Daily Ops, Survival Waves, Campaign Mastery, Skirmish Speedruns) hosted on `amvfeed.com`, plus 12 trackable achievements with live unlock notifications.
- **Daily Ops Challenge («Сводка дня»)** — shared UTC-seeded daily Moscow scenario with 6 tactical mutators and its own global daily leaderboard.
- **3D Moscow Codex («3D-Архив»)** — interactive 3D turntable viewer for all 21 units and 9 base structures with stat sheets, plus personnel dossiers for all 11 campaign COs.
- **Full `RU / EN` Localization & PWA** — automatic browser/OS language detection from the initial WebGL preloader with instant switching in menus and pause screen.

---

## Управление / Controls

| Клавиша / Key | Действие (RU) | Action (EN) |
| :--- | :--- | :--- |
| `WASD` / Стрелки / `MMB` | Движение камеры | Pan camera |
| Колесо мыши / Mouse Wheel | Приближение / отдаление | Zoom in / out |
| `ЛКМ` / `LMB` (рамка / клик) | Выбор юнитов и зданий | Select units & buildings |
| `ПКМ` / `RMB` | Движение / атака / сбор | Move / attack / harvest |
| `Ctrl + 1..9` / `1..9` | Сохранить / выбрать группу | Assign / recall control group |
| `Пробел` / `Space` | Камера на базу | Center camera on HQ |
| `F` | Камера на последнее событие | Jump to last combat / alert |
| `F1` / `F2` / `F3` | Армия на экране / вся армия / харвестер | Screen army / all army / harvester |
| `F11` / `Alt + Enter` | Полноэкранный режим | Toggle fullscreen |
| `Esc` | Меню паузы / отмена | Pause menu / cancel |

---

## Сборка и тестирование / Building & Testing

- **Engine**: [Godot 4.7.2-stable](https://godotengine.org/) (`GL Compatibility` renderer)
- **WebGL & Desktop Export Presets**: configured in [export_presets.cfg](export_presets.cfg) (`Web`, `Windows Desktop`, `Linux`, `macOS` Universal)
- **Localization**: [assets/i18n/en.po](assets/i18n/en.po) (`locale/fallback="ru"`, 1 970 translated strings)
- **Automated Headless Verification Suite**:

```bash
godot --headless --path . --import --quit
godot --headless --path . --script art_src/test_full_campaign.gd
```

Expected output: `TEST_FULL_CAMPAIGN_OK (scripts=..., missions=13)`.

---

## Ссылки / Links

- **Play in Browser (AMVfeed)**: https://amvfeed.com/games/pepelnoe-koltso/
- **AMVfeed Games Catalog**: https://amvfeed.com/games/
- **itch.io Page (WebGL + Win / Linux / macOS)**: https://simfony-star.itch.io/pepelnoe-koltso
- **Author Profile**: https://simfony-star.itch.io/

# Dev Tools Pipeline — «Пепельное кольцо»

Документация подключённых инструментов разработки в `C:\Users\Simfony\Desktop\ms`.

---

## Этап 1 — Базовые CLI-инструменты (установлены и проверены)

### 1. Git (`C:\Program Files\Git\cmd\git.exe`)
- Репозиторий инициализирован в ветке `main` с [.gitignore](file:///C:/Users/Simfony/Desktop/ms/.gitignore) (исключены `cvx_ru/`, `CVX_RU_patch_preview.zip`, `Godot_v*.exe`, `.godot/`, `export/`, крупные дампы `art_src/shots|blend|deploy|verify|look`).
- Быстрая проверка статуса и откат перед правками:
  ```powershell
  git status -s
  git diff --stat
  ```

### 2. FFmpeg / FFprobe (`C:\ffmpeg\bin\ffmpeg.exe`, v8.1.1)
- Скрипт: `tools/audio_pipeline.py`
- Аудит всех треков в `assets/` без изменений:
  ```powershell
  python tools\audio_pipeline.py --audit
  ```
- Конвертация с нормализацией громкости EBU R128 (`loudnorm`) в `.ogg`:
  ```powershell
  python tools\audio_pipeline.py --to-ogg input.wav output.ogg --bitrate 96k
  ```
- Наложение рации / радиофильтра на голосовые реплики юнитов:
  ```powershell
  python tools\audio_pipeline.py --voice-radio raw_voice.wav assets\audio\voice_radio.ogg
  ```

### 3. Asset Optimizers (`gltf-transform` 4.5.1, `oxipng` 10.2.1, `cwebp` 1.6.0)
- Скрипт: `tools/optimize_assets.py`
- Сводка размеров ассетов по расширениям:
  ```powershell
  python tools\optimize_assets.py --audit-all
  ```
- Тестовый прогон без изменения файлов в `assets/`:
  ```powershell
  python tools\optimize_assets.py --dry-run
  ```
- Прямые команды (всегда без Draco `--compress false` для полной совместимости с Godot 4.7.2):
  ```powershell
  gltf-transform optimize in.glb out.glb --compress false
  oxipng -o 4 file.png
  cwebp -q 84 source.png -o target.webp
  ```

---

## Этап 2 — 3D, текстуры и скелетная анимация (установлены и проверены)

### 4. Material Maker 1.7 (`material_maker`)
- Путь: `C:\Users\Simfony\AppData\Local\Microsoft\WinGet\Packages\RodZill4.MaterialMaker_Microsoft.Winget.Source_8wekyb3d8bbwe\material_maker_1_7_windows\material_maker.exe` (также доступен по алиасу `material_maker`).
- Исходные `.ptex`-графы складываем в `art_src/materials/`, экспортируем каналы `512x512` / `1024x1024` (`albedo`, `normal`, `orm`) для Godot 4.7.2 WebGL2 и сжимаем PNG через `oxipng -o 4`.

### 5. Krita 5.3.5
- Путь: `C:\Program Files\Krita (x64)\bin\krita.exe`
- Послойные исходники `.kra` для вывесок, граффити, иконок и декора — в `art_src/materials/` (`*.kra~` исключены в `.gitignore`).

### 6. Mixamo / Tripo / Meshy -> Blender 5.3 -> Godot GLB
- Скрипт: `tools/mixamo_to_glb.py`
- Самотест конвейера (`FBX -> удаление mixamorig: -> нормализация 1.35м и z=0 -> GLB с анимацией`):
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python-exit-code 1 --python tools\mixamo_to_glb.py -- --self-test
  ```
- Конвертация анимированной модели Mixamo `.fbx` или статичного меша Tripo/Meshy:
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python-exit-code 1 --python tools\mixamo_to_glb.py -- --input raw.fbx --output assets\models\unit.glb --height 1.35
  ```

---

## Этап 3 — Звук и русская озвучка (установлены и проверены)

### 7. Piper TTS (`2023.11.14-2`) + русские нейроголоса (`dmitri`, `irina`)
- Бинарник: `C:\Users\Simfony\AppData\Local\Programs\Piper\piper\piper.exe`
- Голосовые модели (`C:\Users\Simfony\AppData\Local\Programs\Piper\voices\`):
  - `ru_RU-dmitri-medium.onnx` (`60.3 MB`) — мужской голос (курьеры, Макс, Орден)
  - `ru_RU-irina-medium.onnx` (`60.3 MB`) — женский голос (Алиса, радиобрифинги)
- Скрипт: `tools/voice_tts.py` (автоматически фильтрует лишние многокодовые фонемы из `.onnx.json` через временный `--config`, подаёт UTF-8 и прогоняет через рацию `audio_pipeline.py --voice-radio`):
  ```powershell
  python tools\voice_tts.py --self-test
  python tools\voice_tts.py --voice dmitri --text "Погнал на самокате!" --output out.ogg --radio
  python tools\voice_tts.py --batch lines.json out_dir --radio
  ```
- Размер одной реплики в рации (Vorbis 24 kHz mono): **~21–27 KB**.

### 8. Audacity 4.0.2
- Путь: `C:\Program Files\Audacity 4\bin\Audacity4.exe`
- Ручное сведение и нарезка SFX / реплик / музыкальных лупов.

---

## Этап 4 — Отладка графики и WebGL2 (установлены и проверены)

### 9. RenderDoc 1.47.0
- GUI: `C:\Program Files\RenderDoc\qrenderdoc.exe`
- CLI: `C:\Program Files\RenderDoc\renderdoccmd.exe`
- Готовый профиль запуска игры в том же OpenGL ES / WebGL2-совместимом рендерере (`gl_compatibility`): `tools/pepelnoe_koltso.cap`.
  - Открой `File -> Open Capture Settings` -> выбери `tools/pepelnoe_koltso.cap` -> `Launch`, затем нажми `F12` для захвата полного GPU-кадра с вызовами отрисовки и шейдерами.

### 10. Spector.js 0.9.33 (WebGL2 в браузере)
- Расширение для Chrome / Edge: [Spector.js (Chrome Web Store)](https://chromewebstore.google.com/detail/spectorjs/denbgaamihkadbghdceggmchnflmhpmk)
- Или запуск без установки расширения прямо в Console DevTools на `https://amvfeed.com/games/pepelnoe-koltso/` из `tools/spector_webgl_snippet.js`.

### 11. Общая проверка всех 4 этапов
```powershell
python tools\check_dev_env.py
```

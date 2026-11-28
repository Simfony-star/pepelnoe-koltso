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

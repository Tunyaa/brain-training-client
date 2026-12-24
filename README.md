# Тренировка мозга

Первый модуль — «100 примеров». На этом этапе доступно ядро генерации. Конкретные правила пяти уровней ожидают сверки со спецификацией 0.45 или новее. Экран показывает состояние разработки.

## Структура

- lib/hundred/generator.dart — чистый Dart. Правило уровня получает источник случайных чисел и индекс задания от 0 до 99. Для каждой серии можно передать новый Random с известным seed.
- lib/main.dart — точка входа Flutter. Интерфейс не вычисляет ответы.
- test/generator_test.dart — проверки контракта генератора и арифметики. Правила в тестах служат только для проверки маршрутизации.

## Запуск

В корне проекта с Flutter stable выполните:

```sh
flutter pub get
flutter analyze
flutter test
flutter create --platforms=android --org dev.tunyaa --project-name brain_training --no-pub platform_host
```

Скопируйте каталог platform_host/android в корень проекта, затем удалите временный platform_host. Выполните `flutter build apk --debug`. APK появится в build/app/outputs/flutter-apk/app-debug.apk.

GitHub Actions выполняет проверки и собирает тестовый APK при обновлении main. В разделе Actions откройте успешный запуск Android и скачайте архив brain-training-debug из Artifacts. Подпись отладочная и может меняться между сборками.

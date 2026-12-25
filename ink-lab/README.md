# MindKata · Проверка почерка / Ink Lab

Это отдельный эксперимент для Android 6+ с собственным идентификатором dev.tunyaa.inklab. Спецификация 0.67. При первом запуске загрузите модель ML Kit EN_US. После загрузки можно отключить интернет. Перепишите каждое число и нажмите «Далее». Для полного прогона первые 20 чисел пишите обычно, остальные 20 быстрее.

Проверка идёт в фоне. Выбирается первый целочисленный вариант без подсказки правильного ответа. Тайм-аут 15 секунд отмечается как сбой. Сверьте все записи, включая совпадения. Процент совпадений зависит и от ошибок при копировании. Отмена отметки сохраняет исходное измерение. Копирование включает текстовые результаты без штрихов. Черновики не сохраняются при перезапуске. Кнопка завершения удаляет данные сеанса. Время ввода включает перерывы, результаты не попадают в статистику тренировок.

Standalone Android 6+ handwriting experiment. Download the ML Kit EN_US model once, then try offline. Copy each number and tap Next. The full run includes 20 normal and 20 faster samples. Each result uses the first integer candidate independently of the prompt. Failures and missing numbers are reported separately. Review every sample before copying the text-only report. Dismissing a flag preserves the raw match rate. Sessions live in memory only. Duration includes breaks.

Build from the repository root with JDK 17, Android SDK 35 and Gradle 8.11.1.

    gradle -p ink-lab testDebugUnitTest assembleDebug

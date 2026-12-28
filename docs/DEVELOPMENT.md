# Запуск і збірка mimbry

## Підготовка

Потрібні Flutter SDK із Dart, Android SDK та Android-телефон або емулятор.
Команди виконуй з кореня проєкту. Перевір середовище:

```powershell
flutter doctor
flutter pub get
```

## Підключення Supabase

Створи локальний файл `supabase.local.json` (не додавай його в Git):

```json
{
  "SUPABASE_URL": "https://YOUR_PROJECT.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "YOUR_PUBLIC_KEY",
  "GOOGLE_BOOKS_API_KEY": "YOUR_GOOGLE_BOOKS_KEY"
}
```

Використовуй публічний publishable/anon ключ Supabase, а не service_role.
Google Books потребує окремого ключа для відповідного джерела пошуку.
У Supabase налаштуй Email Auth і застосуй SQL із `supabase/migrations`
у порядку назв файлів — від найранішої дати до найпізнішої.
Для вже налаштованого проєкту виконуй лише відсутні міграції.
Не видаляй таблиці під час оновлення. Міграція Storage створює приватний
bucket `mimbry-covers` і новий формат бібліотеки; старі дані залишаються резервом.

## Запуск на Android

Увімкни налагодження USB, підключи телефон і підтвердь дозвіл на ньому.
Телефон має бути підключений до інтернету для входу й хмарних даних.

```powershell
flutter devices
flutter run --debug -d DEVICE_ID --dart-define-from-file=supabase.local.json
```

Заміни `DEVICE_ID` ідентифікатором з `flutter devices`.
У терміналі `r` оновлює код, `R` перезапускає застосунок, `q` завершує запуск.
Для оцінки швидкості використовуй фізичний пристрій у release-режимі:

```powershell
flutter run --release -d DEVICE_ID --dart-define-from-file=supabase.local.json
```

## Запуск у браузері

Веб-версія використовує той самий код і ті самі акаунти.

```powershell
flutter run -d edge --web-port=5000 --dart-define-from-file=supabase.local.json
```

Замість `edge` можна вказати `chrome`. Щоб відкрити сайт у своєму браузері
за адресою `http://localhost:5000`, запусти його як сервер:

```powershell
flutter run -d web-server --web-port=5000 --dart-define-from-file=supabase.local.json
```

Готовий сайт для хостингу з'явиться в `build/web`:

```powershell
flutter build web --dart-define-from-file=supabase.local.json
```

Відмінності від телефона:

- обкладинки завантажуються з хмари в пам'ять, а не на диск;
- сканера штрихкодів немає, ISBN вводиться в поле пошуку;
- експорт CSV і JSON зберігає файл у папку завантажень;
- частина книжкових каталогів недоступна через обмеження браузера (CORS);
- на широкому екрані форми, головна й полиці мають окрему розкладку.

## Перевірки

```powershell
flutter analyze
flutter test
```

Перед демонстрацією перевір вхід, додавання книги, сторінки й завершення
читання, повторне відкриття застосунку, жанри, імпорт та чужий вішліст.
Перше завантаження обкладинок потребує інтернету; надалі працює локальний кеш.
Після невдалого завантаження можна натиснути кнопку повтору на обкладинці.
Помилка saveTimeout означає відсутність підтвердження збереження в межах
таймауту; вона сама по собі не доводить, що сервер не виконав запит.
Не очищай дані застосунку під час діагностики незбережених змін.

## APK для демонстрації

```powershell
flutter build apk --release --dart-define-from-file=supabase.local.json
```

Результат: `build/app/outputs/flutter-apk/app-release.apk`.
Поточний Android release використовує debug-підпис: це збірка для тестування,
не підготовлений реліз Google Play. Для публікації потрібен власний ключ підпису.
Не публікуй локальний конфіг разом з APK. Публічні клієнтські ключі можуть
бути прочитані зі збірки; захист даних забезпечують Auth та правила доступу.

## Гілки

- `main` — перевірена версія.
- `dev` — поточна розробка; перевірені зміни переносяться у main.
- `design` — версія з оновленим дизайном застосунку.

Перед комітом перевір `git status` і додавай лише потрібні файли.

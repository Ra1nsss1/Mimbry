// Серверний пошук книги за ISBN.
//
// Браузер не може звертатися до книгарень і Google Books напряму (CORS),
// тож веб-версія питає цю функцію. Знайдену книгу функція одразу зберігає
// в спільний каталог isbn_catalog разом з обкладинкою, і наступна людина
// отримує її миттєво.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

export type Book = {
  isbn: string;
  title: string;
  author: string;
  genre: string;
  pages: number | null;
  publisher: string;
  language: string;
  cover_url: string | null;
  source_url: string | null;
};

// ---------- ISBN ----------

function checkDigit(first12: string): number {
  let sum = 0;
  for (let i = 0; i < 12; i++) sum += Number(first12[i]) * (i % 2 === 0 ? 1 : 3);
  return (10 - (sum % 10)) % 10;
}

/** ISBN-10 або ISBN-13 у 13 цифр, як canonicalIsbn у застосунку. */
export function canonicalIsbn(input: string): string | null {
  let value = String(input ?? "").trim().replace(/^ISBN(?:-1[03])?:?\s*/i, "");
  value = value.replace(/[\s\-‐‑–—]/g, "").toUpperCase();
  if (/^\d{9}[\dX]$/.test(value)) {
    let sum = 0;
    for (let i = 0; i < 10; i++) {
      sum += (10 - i) * (value[i] === "X" ? 10 : Number(value[i]));
    }
    if (sum % 11 !== 0) return null;
    const base = `978${value.slice(0, 9)}`;
    value = `${base}${checkDigit(base)}`;
  }
  if (!/^97[89]\d{10}$/.test(value)) return null;
  return checkDigit(value.slice(0, 12)) === Number(value[12]) ? value : null;
}

// ---------- Обкладинки ----------

/** Ті самі дозволені адреси, що й _allowedCover у застосунку. */
export function allowedCover(raw: string | null | undefined): URL | null {
  if (!raw) return null;
  let url: URL;
  try {
    url = new URL(raw.trim());
  } catch {
    return null;
  }
  if (url.protocol === "http:") url.protocol = "https:";
  if (url.protocol !== "https:" || url.username || url.password || url.port) return null;
  const knigoland = url.hostname === "knigoland.com.ua" && url.pathname === "/_next/image" &&
    (() => {
      try {
        const inner = new URL(url.searchParams.get("url") ?? "");
        return inner.protocol === "https:" && inner.hostname === "admin.knigoland.com.ua" &&
          inner.pathname.startsWith("/assets/");
      } catch {
        return false;
      }
    })();
  const detmir = url.hostname === "detmir.com.ua" &&
    url.pathname.startsWith("/wa-data/public/shop/products/");
  const vivat = url.hostname === "vivat.com.ua" && url.pathname.startsWith("/storage/");
  const known = [
    "books.google.com",
    "books.googleusercontent.com",
    "covers.openlibrary.org",
  ].includes(url.hostname);
  return knigoland || detmir || vivat || known ? url : null;
}

/** Тип картинки за першими байтами. Сервер може назвати що завгодно image/jpeg. */
export function imageType(bytes: Uint8Array): { ext: string; mime: string } | null {
  if (bytes.length > 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { ext: "jpg", mime: "image/jpeg" };
  }
  if (bytes.length > 8 && bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e) {
    return { ext: "png", mime: "image/png" };
  }
  const text = new TextDecoder().decode(bytes.slice(0, 12));
  if (text.startsWith("RIFF") && text.slice(8, 12) === "WEBP") {
    return { ext: "webp", mime: "image/webp" };
  }
  return null;
}

// ---------- Жанр ----------

/** Копія catalogGenre із застосунку: категорії провайдера → наш жанр. */
export function catalogGenre(categories: string[]): string {
  const text = categories.join(" / ").toLowerCase();
  const rules: [string, string[]][] = [
    ["Наукова фантастика", ["science fiction", "science-fiction", "наукова фантастика"]],
    ["Фентезі", ["fantasy", "фентезі"]],
    ["Трилер", ["thriller", "трилер"]],
    ["Детектив", ["detective", "mystery", "детектив"]],
    ["Жахи", ["horror", "жахи"]],
    ["Романтика", ["romance", "romantic fiction", "романтика", "любовні романи"]],
    ["Історичний роман", ["historical fiction", "історичні романи", "історичний роман"]],
    ["Біографія", ["biography", "autobiography", "memoir", "біограф", "мемуари"]],
    ["Поезія", ["poetry", "поезія"]],
    ["Психологія", ["psychology", "психологія"]],
    ["Бізнес", ["business", "economics", "бізнес", "економіка"]],
    ["Дитяча література", ["juvenile", "children's", "дитяча література"]],
    ["Історія", ["history", "історія"]],
  ];
  const genres = rules.filter(([, words]) => words.some((w) => text.includes(w))).map(([g]) => g);
  const fiction = /(^|[\s/])fiction($|[\s/])/.test(text) || text.includes("художня література");
  if (genres.length === 0 && fiction) genres.push("Художня література");
  return genres.slice(0, 3).join(", ");
}

// ---------- Розбір відповідей ----------

const clean = (v: unknown) => (typeof v === "string" ? v.trim() : "");
const pagesOf = (v: unknown) =>
  typeof v === "number" && Number.isInteger(v) && v > 0 && v <= 100000 ? v : null;
const broken = (v: string) => v.includes("�");

function empty(isbn: string): Book {
  return {
    isbn,
    title: "",
    author: "",
    genre: "",
    pages: null,
    publisher: "",
    language: "",
    cover_url: null,
    source_url: null,
  };
}

/** Google Books: лише видання з цим самим ISBN. */
export function parseGoogle(data: unknown, isbn: string): Book | null {
  const items = (data as { items?: unknown[] })?.items;
  if (!Array.isArray(items)) return null;
  for (const item of items) {
    const v = (item as { volumeInfo?: Record<string, unknown> })?.volumeInfo;
    if (!v) continue;
    const ids = Array.isArray(v.industryIdentifiers) ? v.industryIdentifiers : [];
    const own = ids.some((id) => canonicalIsbn(clean((id as { identifier?: unknown }).identifier)) === isbn);
    const title = clean(v.title);
    if (!own || !title || broken(title)) continue;
    const images = (v.imageLinks ?? {}) as Record<string, unknown>;
    const cover = ["extraLarge", "large", "medium", "small", "thumbnail", "smallThumbnail"]
      .map((k) => allowedCover(clean(images[k])))
      .find((u) => u !== null);
    const authors = Array.isArray(v.authors) ? v.authors.map(clean).filter((a) => a && !broken(a)) : [];
    const categories = Array.isArray(v.categories) ? v.categories.map(clean) : [];
    return {
      ...empty(isbn),
      title,
      author: authors.join(", "),
      genre: catalogGenre(categories),
      pages: pagesOf(v.pageCount),
      publisher: clean(v.publisher),
      language: clean(v.language).toLowerCase(),
      cover_url: cover?.toString() ?? null,
      source_url: clean((item as { volumeInfo?: { infoLink?: unknown } }).volumeInfo?.infoLink) || null,
    };
  }
  return null;
}

/** Open Library /api/books?jscmd=data. */
export function parseOpenLibrary(data: unknown, isbn: string): Book | null {
  const v = (data as Record<string, Record<string, unknown>>)?.[`ISBN:${isbn}`];
  const title = clean(v?.title);
  if (!v || !title || broken(title)) return null;
  const names = (list: unknown) =>
    (Array.isArray(list) ? list : []).map((x) => clean((x as { name?: unknown }).name)).filter((x) => x && !broken(x));
  const cover = v.cover as Record<string, unknown> | undefined;
  return {
    ...empty(isbn),
    title,
    author: names(v.authors).join(", "),
    genre: catalogGenre(names(v.subjects)),
    pages: pagesOf(v.number_of_pages),
    publisher: names(v.publishers).join(", "),
    cover_url: allowedCover(clean(cover?.large) || clean(cover?.medium))?.toString() ?? null,
    source_url: clean(v.url) || null,
  };
}

function plain(html: string): string {
  return html.replace(/<[^>]*>/g, " ").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"').replace(/&#039;/g, "'").replace(/\s+/g, " ").trim();
}

function products(html: string): Record<string, unknown>[] {
  const result: Record<string, unknown>[] = [];
  const re = /<script\b[^>]*type\s*=\s*["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi;
  for (const match of html.matchAll(re)) {
    try {
      const data = JSON.parse(match[1]);
      if (data && data["@type"] === "Product") result.push(data);
    } catch {
      // Пошкоджений блок пропускаємо.
    }
  }
  return result;
}

/** Посилання на картки товарів у пошуку Detmir. */
export function detmirLinks(html: string): string[] {
  const links = new Set<string>();
  for (const m of html.matchAll(/href\s*=\s*["']([^"']+)["']/gi)) {
    try {
      const url = new URL(m[1].trim(), "https://detmir.com.ua");
      if (url.hostname === "detmir.com.ua" && /^\/product\/\d+\/$/.test(url.pathname)) {
        links.add(`https://detmir.com.ua${url.pathname}`);
      }
    } catch {
      // Невалідне посилання.
    }
  }
  return [...links].slice(0, 2);
}

/** Картка Detmir: беремо лише якщо ISBN товару збігається. */
export function parseDetmir(html: string, isbn: string, page: string): Book | null {
  const fields: Record<string, string> = {};
  for (const row of html.matchAll(/<tr\b[^>]*>([\s\S]*?)<\/tr>/gi)) {
    const cells = [...row[1].matchAll(/<td\b[^>]*>([\s\S]*?)<\/td>/gi)];
    if (cells.length >= 2) fields[plain(cells[0][1]).toLowerCase()] = plain(cells[1][1]);
  }
  for (const product of products(html)) {
    if (canonicalIsbn(String(product.gtin13 ?? "")) !== isbn) continue;
    if (canonicalIsbn(fields["isbn"] ?? "") !== isbn) continue;
    const title = clean(product.name);
    if (!title) continue;
    return {
      ...empty(isbn),
      title,
      author: fields["автор"] ?? "",
      genre: fields["жанр"] ?? "",
      pages: pagesOf(Number(fields["кількість сторінок"])),
      cover_url: allowedCover(clean(product.image))?.toString() ?? null,
      source_url: page,
    };
  }
  return null;
}

/** Посилання на картки в пошуку Книголенду. */
export function knigolandLinks(html: string): string[] {
  const links = new Set<string>();
  for (const m of html.matchAll(/href=["']([^"']+)["']/g)) {
    try {
      const url = new URL(m[1], "https://knigoland.com.ua");
      if (url.hostname === "knigoland.com.ua" && /^\/[a-z0-9-]+-item$/.test(url.pathname)) {
        links.add(`https://knigoland.com.ua${url.pathname}`);
      }
    } catch {
      // Невалідне посилання.
    }
  }
  return [...links].slice(0, 2);
}

/** Картка Книголенду: ISBN беремо з поля товару, а не з рекомендацій. */
export function parseKnigoland(html: string, isbn: string, page: string): Book | null {
  const field = /<span\b[^>]*>ISBN<\/span>[\s\S]{0,350}?<span>([0-9 -]+)<\/span>/i.exec(html);
  if (!field || canonicalIsbn(field[1]) !== isbn) return null;
  for (const product of products(html)) {
    const title = clean(product.name);
    const image = Array.isArray(product.image) ? product.image[0] : product.image;
    let inner: URL;
    try {
      inner = new URL(clean(image));
    } catch {
      continue;
    }
    if (!title || inner.protocol !== "https:" || inner.hostname !== "admin.knigoland.com.ua" ||
      !inner.pathname.startsWith("/assets/")) continue;
    const cover = new URL("https://knigoland.com.ua/_next/image");
    cover.searchParams.set("url", inner.toString());
    cover.searchParams.set("w", "640");
    cover.searchParams.set("q", "75");
    return { ...empty(isbn), title, cover_url: cover.toString(), source_url: page };
  }
  return null;
}

// Пошук Vivat не знаходить книги ні за ISBN, ні за назвою, але адреса
// картки — це назва латинкою: «Гості на літо» → /product/hosti-na-lito/.
// Тому з назви, яку знайшли інші джерела, складаємо можливі адреси.
const letters: Record<string, string> = {
  а: "a", б: "b", в: "v", г: "h", ґ: "g", д: "d", е: "e", є: "ie", ж: "zh", з: "z",
  и: "y", і: "i", ї: "i", й: "i", к: "k", л: "l", м: "m", н: "n", о: "o", п: "p",
  р: "r", с: "s", т: "t", у: "u", ф: "f", х: "kh", ц: "ts", ч: "ch", ш: "sh",
  щ: "shch", ь: "", ю: "iu", я: "ia", "'": "", "’": "", "ʼ": "",
};
// На початку слова за офіційною транслітерацією: Як → yak, Європа → yevropa.
const atStart: Record<string, string> = { є: "ye", ї: "yi", й: "y", ю: "yu", я: "ya" };

function slug(title: string, official: boolean): string {
  let result = "";
  let previous = "";
  for (const ch of title.toLowerCase()) {
    const start = !/\p{L}/u.test(previous) || "'’ʼ".includes(previous);
    if (ch in letters) result += official && start && ch in atStart ? atStart[ch] : letters[ch];
    else if (/[a-z0-9]/.test(ch)) result += ch;
    else result += "-";
    previous = ch;
  }
  return result.replace(/-+/g, "-").replace(/^-|-$/g, "");
}

/** Можливі адреси картки Vivat для знайдених назв, не більше трьох. */
export function vivatLinks(titles: string[]): string[] {
  const slugs = new Set<string>();
  for (const title of titles) {
    // «Гості на літо. Мартіні клуб. Книга 2» → беремо й коротку назву до крапки.
    for (const part of [title.split(/\s*[.:,?!(–—]\s*/)[0], title]) {
      for (const official of [false, true]) {
        const value = slug(part, official);
        if (value.length >= 3) slugs.add(value);
      }
    }
  }
  return [...slugs].slice(0, 3).map((s) => `https://vivat.com.ua/product/${s}/`);
}

/** Картка Vivat: дані лежать у __NEXT_DATA__, ISBN має збігатися. */
export function parseVivat(html: string, isbn: string, page: string): Book | null {
  const script = /<script\b[^>]*id\s*=\s*["']__NEXT_DATA__["'][^>]*>([\s\S]*?)<\/script>/i.exec(html);
  if (!script) return null;
  let product: Record<string, unknown>;
  try {
    product = JSON.parse(script[1])?.props?.pageProps?.product;
  } catch {
    return null;
  }
  if (!product || typeof product !== "object") return null;
  const characteristics = Array.isArray(product.allCharacteristics) ? product.allCharacteristics : [];
  const field = (code: string) => {
    const item = characteristics.find((c) => (c as { code?: unknown })?.code === code) as
      | { value?: unknown }
      | undefined;
    return (Array.isArray(item?.value) ? item.value : [])
      .map((v) => clean((v as { text?: unknown })?.text)).filter(Boolean).join(", ");
  };
  if (canonicalIsbn(field("ean_isbn")) !== isbn) return null;
  const title = clean(product.title);
  if (!title) return null;
  const categories = (Array.isArray(product.breadcrumbs) ? product.breadcrumbs : [])
    .filter((b) => clean((b as { url?: unknown })?.url).includes("category/"))
    .map((b) => clean((b as { label?: unknown })?.label))
    .filter((label) => label && label !== "Книги");
  const image = clean(product.image);
  const language = field("language").toLowerCase();
  return {
    ...empty(isbn),
    title,
    author: field("author_code_entityelement"),
    genre: catalogGenre(categories),
    pages: pagesOf(Number(field("pages_num"))),
    publisher: field("publisher_code_entityelement"),
    language: language.includes("україн") ? "uk" : language,
    cover_url: image ? allowedCover(new URL(image, "https://vivat.com.ua").toString())?.toString() ?? null : null,
    source_url: page,
  };
}

async function findVivat(titles: string[], isbn: string): Promise<Book | null> {
  for (const link of vivatLinks(titles)) {
    const html = await fetchText(link);
    const book = html ? parseVivat(html, isbn, link) : null;
    if (book) return book;
  }
  return null;
}

/** Як fillMissing у застосунку: перше джерело головне, наступні лише доповнюють. */
export function merge(sources: (Book | null | undefined)[]): Book | null {
  let result: Book | null = null;
  for (const book of sources) {
    if (!book || !book.title) continue;
    if (!result) {
      result = { ...book };
      continue;
    }
    result.author ||= book.author;
    result.genre ||= book.genre;
    result.pages ??= book.pages;
    result.publisher ||= book.publisher;
    result.language ||= book.language;
    result.cover_url ??= book.cover_url;
    result.source_url ??= book.source_url;
  }
  return result;
}

/** Чи є в каталозі все потрібне, щоб не шукати знову. */
export function complete(book: Partial<Book> | null | undefined): boolean {
  return !!book?.title && !!book.cover_url && !!book.pages && !!book.genre &&
    book.genre !== "Художня література";
}

// ---------- Сервер ----------

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Content-Type": "application/json",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers });

async function fetchText(url: string): Promise<string | null> {
  try {
    const response = await fetch(url, {
      headers: { "User-Agent": "mimbry-catalog/1.0" },
      signal: AbortSignal.timeout(7000),
    });
    if (!response.ok) return null;
    const text = await response.text();
    return text.length > 3_000_000 ? null : text;
  } catch {
    return null;
  }
}

async function fetchJson(url: string): Promise<unknown> {
  const text = await fetchText(url);
  try {
    return text ? JSON.parse(text) : null;
  } catch {
    return null;
  }
}

async function bookshop(
  search: string,
  links: (html: string) => string[],
  parse: (html: string, isbn: string, page: string) => Book | null,
  isbn: string,
): Promise<Book | null> {
  const html = await fetchText(search);
  if (!html) return null;
  for (const link of links(html)) {
    const page = await fetchText(link);
    const book = page ? parse(page, isbn, link) : null;
    if (book) return book;
  }
  return null;
}

async function downloadCover(url: string): Promise<{ bytes: Uint8Array; ext: string; mime: string } | null> {
  if (!allowedCover(url)) return null;
  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(7000) });
    if (!response.ok) return null;
    const bytes = new Uint8Array(await response.arrayBuffer());
    const type = imageType(bytes);
    // Менше 3 КБ — зазвичай заглушка «немає обкладинки».
    if (!type || bytes.length < 3000 || bytes.length > 1_000_000) return null;
    return { bytes, ...type };
  } catch {
    return null;
  }
}

async function saveCover(admin: SupabaseClient, book: Book, extra: string[]): Promise<string | null> {
  const candidates = [
    book.cover_url,
    ...extra,
    `https://covers.openlibrary.org/b/isbn/${book.isbn}-L.jpg?default=false`,
  ].filter((u): u is string => !!u);
  for (const url of new Set(candidates)) {
    const image = await downloadCover(url);
    if (!image) continue;
    const name = `${book.isbn}.${image.ext}`;
    const { error } = await admin.storage.from("catalog-covers")
      .upload(name, image.bytes, { contentType: image.mime, upsert: true });
    if (error) continue;
    return admin.storage.from("catalog-covers").getPublicUrl(name).data.publicUrl;
  }
  return null;
}

export async function lookup(admin: SupabaseClient, isbn: string, googleKey: string) {
  const { data: stored } = await admin.from("isbn_catalog")
    .select("isbn,title,author,genre,pages,publisher,language,cover_url,source_url")
    .eq("isbn", isbn).maybeSingle();
  if (complete(stored)) return stored;

  const [detmir, knigoland, google, openLibrary] = await Promise.all([
    bookshop(`https://detmir.com.ua/search/?query=${isbn}`, detmirLinks, parseDetmir, isbn),
    bookshop(`https://knigoland.com.ua/search/?q=${isbn}`, knigolandLinks, parseKnigoland, isbn),
    googleKey
      ? fetchJson(`https://www.googleapis.com/books/v1/volumes?q=isbn:${isbn}&maxResults=10&printType=books&key=${googleKey}`)
        .then((data) => parseGoogle(data, isbn))
      : Promise.resolve(null),
    fetchJson(`https://openlibrary.org/api/books?bibkeys=ISBN:${isbn}&jscmd=data&format=json`)
      .then((data) => parseOpenLibrary(data, isbn)),
  ]);
  const first = [detmir, knigoland, google, openLibrary];
  // Якщо чогось бракує, пробуємо картку Vivat за вже знайденою назвою.
  const vivat = complete(merge([stored as Book | null, ...first]))
    ? null
    : await findVivat([stored?.title, ...first.map((b) => b?.title)].filter((t): t is string => !!t), isbn);
  // Український книжковий магазин точніший за Google, тому він перший.
  const found = merge([stored as Book | null, detmir, knigoland, vivat, google, openLibrary]);
  if (!found) return null;

  // Обкладинка з нашого сховища вже є — не качаємо знову.
  const ownCover = found.cover_url?.includes("/storage/v1/object/public/catalog-covers/");
  if (!ownCover) {
    const others = [detmir, knigoland, vivat, google, openLibrary].map((b) => b?.cover_url ?? "");
    found.cover_url = await saveCover(admin, found, others);
  }

  const row = { ...found, updated_at: new Date().toISOString() };
  if (stored) {
    // Наявні дані каталогу не перезаписуємо, лише доповнюємо порожні поля.
    const patch: Record<string, unknown> = { updated_at: row.updated_at };
    for (const key of ["author", "genre", "pages", "publisher", "language", "cover_url", "source_url"] as const) {
      if (!stored[key] && row[key]) patch[key] = row[key];
    }
    await admin.from("isbn_catalog").update(patch).eq("isbn", isbn);
  } else {
    await admin.from("isbn_catalog").insert(row);
  }
  return found;
}

// Сервер запускається лише в Supabase (там завжди є SUPABASE_URL).
// У тестах змінних середовища немає, і файл просто дає функції для перевірки.
const deployed = (() => {
  try {
    return !!Deno.env.get("SUPABASE_URL");
  } catch {
    return false;
  }
})();

if (deployed) {
  Deno.serve(async (request) => {
    if (request.method === "OPTIONS") return new Response("ok", { headers });
    if (request.method !== "POST") return reply({ error: "method" }, 405);

    const url = Deno.env.get("SUPABASE_URL")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false },
    });
    // Лише зареєстровані користувачі mimbry, гостям не можна.
    const token = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data: auth } = await admin.auth.getUser(token);
    if (!auth?.user || auth.user.is_anonymous) return reply({ error: "auth" }, 401);

    let body: { isbn?: unknown };
    try {
      body = await request.json();
    } catch {
      return reply({ error: "body" }, 400);
    }
    const isbn = canonicalIsbn(String(body.isbn ?? ""));
    if (!isbn) return reply({ error: "isbn" }, 400);

    try {
      const book = await lookup(admin, isbn, Deno.env.get("GOOGLE_BOOKS_API_KEY") ?? "");
      return reply({ book });
    } catch (error) {
      console.error(error);
      return reply({ error: "lookup" }, 500);
    }
  });
}

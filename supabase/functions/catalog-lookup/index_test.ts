import { assertEquals } from "jsr:@std/assert@1";
import {
  allowedCover,
  canonicalIsbn,
  catalogGenre,
  complete,
  detmirLinks,
  imageType,
  knigolandLinks,
  merge,
  parseDetmir,
  parseGoogle,
  parseKnigoland,
  parseOpenLibrary,
  parseVivat,
  vivatLinks,
} from "./index.ts";

const isbn = "9786171514133";

Deno.test("ISBN: дефіси, ISBN-10 і контрольна цифра", () => {
  assertEquals(canonicalIsbn("978-617-151-413-3"), isbn);
  assertEquals(canonicalIsbn("ISBN: 0-306-40615-2"), "9780306406157");
  assertEquals(canonicalIsbn("9786171514134"), null);
  assertEquals(canonicalIsbn("abc"), null);
});

Deno.test("обкладинки лише з дозволених адрес", () => {
  assertEquals(allowedCover("http://books.google.com/x?id=1")?.protocol, "https:");
  assertEquals(allowedCover("https://evil.example/cover.jpg"), null);
  assertEquals(allowedCover("https://user@covers.openlibrary.org/b/1.jpg"), null);
  assertEquals(allowedCover("https://detmir.com.ua/wa-data/public/shop/products/1.jpg") !== null, true);
  assertEquals(allowedCover("https://detmir.com.ua/other/1.jpg"), null);
});

Deno.test("тип картинки визначається за байтами", () => {
  assertEquals(imageType(new Uint8Array([0xff, 0xd8, 0xff, 0xe0]))?.ext, "jpg");
  assertEquals(imageType(new Uint8Array([0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10, 0]))?.ext, "png");
  assertEquals(imageType(new TextEncoder().encode("<html>")), null);
});

Deno.test("жанр як у застосунку", () => {
  assertEquals(catalogGenre(["Fiction / Fantasy / Epic"]), "Фентезі");
  assertEquals(catalogGenre(["Fiction"]), "Художня література");
  assertEquals(catalogGenre(["Book clubs (Discussion groups)"]), "");
});

Deno.test("Google: лише видання з тим самим ISBN", () => {
  const data = {
    items: [
      { volumeInfo: { title: "Інша", industryIdentifiers: [{ identifier: "9780306406157" }] } },
      {
        volumeInfo: {
          title: "Гості на літо",
          authors: ["Тесс Ґеррітсен"],
          pageCount: 368,
          categories: ["Fiction / Thrillers"],
          industryIdentifiers: [{ identifier: isbn }],
          imageLinks: { thumbnail: "http://books.google.com/books/content?id=1" },
        },
      },
    ],
  };
  const book = parseGoogle(data, isbn)!;
  assertEquals(book.title, "Гості на літо");
  assertEquals(book.pages, 368);
  assertEquals(book.genre, "Трилер");
  assertEquals(book.cover_url, "https://books.google.com/books/content?id=1");
  assertEquals(parseGoogle({ items: [data.items[0]] }, isbn), null);
});

Deno.test("Open Library", () => {
  const book = parseOpenLibrary({
    [`ISBN:${isbn}`]: {
      title: "Title",
      authors: [{ name: "A" }],
      number_of_pages: 100,
      cover: { large: "https://covers.openlibrary.org/b/id/1-L.jpg" },
    },
  }, isbn)!;
  assertEquals(book.author, "A");
  assertEquals(book.cover_url, "https://covers.openlibrary.org/b/id/1-L.jpg");
  assertEquals(parseOpenLibrary({}, isbn), null);
});

Deno.test("Detmir: посилання й картка лише свого ISBN", () => {
  assertEquals(
    detmirLinks('<a href="/product/123/">x</a><a href="https://evil.example/product/1/">y</a>'),
    ["https://detmir.com.ua/product/123/"],
  );
  const page = (gtin: string) => `
    <table><tr><td>ISBN</td><td>${gtin}</td></tr>
    <tr><td>Автор</td><td>Тесс Ґеррітсен</td></tr>
    <tr><td>Кількість сторінок</td><td>368</td></tr></table>
    <script type="application/ld+json">{"@type":"Product","name":"Гості на літо","gtin13":"${gtin}",
    "image":"https://detmir.com.ua/wa-data/public/shop/products/1.jpg"}</script>`;
  const book = parseDetmir(page(isbn), isbn, "https://detmir.com.ua/product/1/")!;
  assertEquals(book.author, "Тесс Ґеррітсен");
  assertEquals(book.pages, 368);
  assertEquals(parseDetmir(page("9780306406157"), isbn, ""), null);
});

Deno.test("Книголенд: ISBN із поля товару", () => {
  assertEquals(knigolandLinks('<a href="/gosti-na-lito-item">x</a><a href="/about">y</a>'), [
    "https://knigoland.com.ua/gosti-na-lito-item",
  ]);
  const html = `<span class="a">ISBN</span><div><span>978-617-151-413-3</span></div>
    <script type="application/ld+json">{"@type":"Product","name":"Гості на літо",
    "image":["https://admin.knigoland.com.ua/assets/1.jpg"]}</script>`;
  const book = parseKnigoland(html, isbn, "https://knigoland.com.ua/x-item")!;
  assertEquals(book.title, "Гості на літо");
  assertEquals(allowedCover(book.cover_url) !== null, true);
  assertEquals(parseKnigoland(html.replace("413-3", "413-4"), isbn, ""), null);
});

Deno.test("об'єднання: перше джерело головне", () => {
  const base = {
    isbn, author: "", genre: "", pages: null, publisher: "", language: "", cover_url: null, source_url: null,
  };
  const book = merge([
    null,
    { ...base, title: "З книгарні", author: "Автор" },
    { ...base, title: "З Google", author: "Інший", pages: 300, genre: "Трилер", cover_url: "c" },
  ])!;
  assertEquals(book.title, "З книгарні");
  assertEquals(book.author, "Автор");
  assertEquals(book.pages, 300);
  assertEquals(complete(book), true);
  assertEquals(complete({ ...book, genre: "Художня література" }), false);
  assertEquals(merge([null, undefined]), null);
});

Deno.test("Vivat: адреса картки з назви", () => {
  assertEquals(vivatLinks(["Гості на літо. Мартіні клуб. Книга 2 – Тесс Ґеррітсен"])[0],
    "https://vivat.com.ua/product/hosti-na-lito/");
  assertEquals(vivatLinks(["Як українці зруйнували імперію зла"]).includes(
    "https://vivat.com.ua/product/yak-ukraintsi-zruinuvaly-imperiiu-zla/",
  ), true);
  assertEquals(vivatLinks(["Кайдашева сім’я"]).includes("https://vivat.com.ua/product/kaidasheva-simia/"), true);
  assertEquals(vivatLinks(["a", "Гості", "Б", "В", "Г"]).length <= 3, true);
});

Deno.test("Vivat: картка лише свого ISBN", () => {
  const page = (code: string) => `<script id="__NEXT_DATA__" type="application/json">${JSON.stringify({
    props: { pageProps: { product: {
      title: "Гості на літо",
      image: "/storage/1.d/files/6/5/65d835c2_1.png",
      breadcrumbs: [
        { label: "Книги", url: "/category/knyhy/" },
        { label: "Зарубіжні трилери", url: "/category/zarubizhni-trylery/" },
        { label: "Гості на літо", url: "/product/hosti-na-lito/" },
      ],
      allCharacteristics: [
        { code: "ean_isbn", value: [{ text: code }] },
        { code: "pages_num", value: [{ text: "368" }] },
        { code: "author_code_entityelement", value: [{ text: "Тесс Ґеррітсен" }] },
        { code: "language", value: [{ text: "Українська" }] },
      ],
    } } },
  })}</script>`;
  const book = parseVivat(page(isbn), isbn, "https://vivat.com.ua/product/hosti-na-lito/")!;
  assertEquals(book.pages, 368);
  assertEquals(book.genre, "Трилер");
  assertEquals(book.language, "uk");
  assertEquals(book.cover_url, "https://vivat.com.ua/storage/1.d/files/6/5/65d835c2_1.png");
  assertEquals(parseVivat(page("9780306406157"), isbn, ""), null);
  assertEquals(parseVivat("<html></html>", isbn, ""), null);
});

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import robots from "../src/app/robots";
import sitemap from "../src/app/sitemap";
import { HOME_FIGURES } from "../src/lib/home-prices";
import { LOT_FIGURES } from "../src/lib/lot-figures";
import { APP_STORE_ID, GUIDES, homeStructuredData, PUBLIC_PAGES, pageMetadata, type PublicPath } from "../src/lib/site";

const paths = Object.keys(PUBLIC_PAGES) as PublicPath[];

/** How Google reads robots.txt: the longest matching rule wins, and a tie allows. */
function mayRead(path: string): boolean {
  const rules = [robots().rules].flat();
  const longest = (kind: "allow" | "disallow") => Math.max(-1, ...rules
    .flatMap(rule => rule[kind] ?? [])
    .filter(prefix => path.startsWith(prefix))
    .map(prefix => prefix.length));
  return longest("allow") >= longest("disallow");
}

test("search engines can read the prices shown on public pages, and no other API", () => {
  assert.equal(mayRead("/api/home-prices"), true);
  for (const path of ["/api/identify", "/api/lookup", "/api/stripe/webhook"]) assert.equal(mayRead(path), false, path);
});

test("search engines can read every public page, and no page behind a sign-in", () => {
  for (const path of paths) assert.equal(mayRead(path), true, path);
  for (const path of ["/account", "/bulk", "/upgrade", "/onboarding"]) assert.equal(mayRead(path), false, path);
});

test("the sitemap lists every public page with the day it really changed", () => {
  const entries = sitemap();
  assert.deepEqual(entries.map(entry => new URL(entry.url).pathname), paths);
  for (const [index, path] of paths.entries()) {
    assert.equal(entries[index].lastModified, PUBLIC_PAGES[path].updated);
    assert.ok(Date.parse(PUBLIC_PAGES[path].updated) <= Date.now(), `${path} is dated in the future`);
  }
});

test("each public page names its own address and gives links their own preview", () => {
  for (const path of paths) {
    const { title, description } = PUBLIC_PAGES[path];
    const metadata = pageMetadata(path);
    assert.equal(metadata.title, title);
    assert.equal(metadata.description, description);
    assert.equal(metadata.alternates?.canonical, path);
    assert.equal(metadata.openGraph?.url, path);
    assert.equal(metadata.openGraph?.title, title);
    assert.equal(metadata.openGraph?.description, description);
    assert.deepEqual(metadata.openGraph?.images, metadata.twitter?.images);
  }
});

test("every public page uses its own entry, so none claims to be another page", () => {
  for (const path of paths) {
    const source = readFileSync(`src/app${path === "/" ? "" : path}/page.tsx`, "utf8");
    assert.ok(source.includes(`export const metadata = pageMetadata("${path}");`), path);
  }
});

test("the homepage links to every guide, so visitors and search engines can find them", () => {
  assert.equal(GUIDES.length, 6);
  assert.ok(readFileSync("src/app/page.tsx", "utf8").includes("GUIDES.map("));
});

test("the site gives search engines one name, and never the old one", () => {
  const site = homeStructuredData["@graph"].find(item => item["@type"] === "WebSite");
  assert.ok(site && "name" in site && "url" in site);
  assert.equal(site.name, "BrickValue");
  assert.equal(site.url, "https://brickvalue.live/");
  assert.doesNotMatch(JSON.stringify([homeStructuredData, PUBLIC_PAGES]), /BrickVal(?!ue)/);
});

test("Safari offers the app on public pages, and leaves the scanner and payment pages alone", () => {
  for (const path of paths) assert.deepEqual(pageMetadata(path).itunes, { appId: APP_STORE_ID }, path);
  assert.ok(!readFileSync("src/app/layout.tsx", "utf8").includes("itunes"));
});

test("titles and descriptions are unique and short enough to show in full", () => {
  const pages = Object.values(PUBLIC_PAGES);
  assert.equal(new Set(pages.map(page => page.title)).size, pages.length);
  assert.equal(new Set(pages.map(page => page.description)).size, pages.length);
  for (const { title, description } of pages) {
    assert.ok(title.length <= 60, `${title.length} characters: ${title}`);
    assert.ok(description.length >= 70 && description.length <= 160, `${description.length} characters: ${description}`);
  }
});

test("the named figures are the ones we load prices for, in the same order", () => {
  assert.deepEqual(HOME_FIGURES, LOT_FIGURES.map(figure => figure.id));
  assert.deepEqual(HOME_FIGURES, ["sh0047", "sh0010", "sh0025a", "sh0009", "sh0015", "sh0145"]);
});

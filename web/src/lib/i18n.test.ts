import { getLang, setLang } from "./i18n";

afterEach(() => setLang("en"));

it("remembers the language, and tells the browser", () => {
  setLang("fr");
  expect(getLang()).toBe("fr");
  expect(localStorage.getItem("gecko.lang")).toBe("fr");
  expect(document.documentElement.lang).toBe("fr");
});

import { describe, expect, it } from "vitest";
import { contactLinks, hasContact, NO_CONTACT } from "@/lib/contact";

describe("contactLinks", () => {
  it("shows nothing for a cafe without contact details", () => {
    expect(contactLinks(null)).toEqual(NO_CONTACT);
    expect(hasContact(contactLinks({}))).toBe(false);
  });

  it("turns a phone number into a call link and keeps how it was typed", () => {
    expect(contactLinks({ phone: "091 980-6868" }).phone).toEqual({ href: "tel:0919806868", label: "091 980-6868" });
    expect(contactLinks({ phone: "+218 91 234 5678" }).phone?.href).toBe("tel:+218912345678");
  });

  it("drops a phone or WhatsApp value that is not a number", () => {
    const contact = contactLinks({ phone: "javascript:alert(1)", whatsapp: "call me" });
    expect(contact.phone).toBeNull();
    expect(contact.whatsapp).toBeNull();
  });

  it("opens WhatsApp with the international number", () => {
    expect(contactLinks({ whatsapp: "+218 91 234 5678" }).whatsapp?.href).toBe("https://wa.me/218912345678");
    expect(contactLinks({ whatsapp: "00218912345678" }).whatsapp?.href).toBe("https://wa.me/218912345678");
  });

  it("uses the admin's map link, or searches the address in maps", () => {
    const linked = contactLinks({ address: "Benghazi", map_url: "https://maps.app.goo.gl/abc" });
    expect(linked.place).toEqual({ href: "https://maps.app.goo.gl/abc", label: "Benghazi" });
    const searched = contactLinks({ address: "Benghazi, Libya" });
    expect(searched.place?.href).toBe("https://www.google.com/maps/search/?api=1&query=Benghazi%2C%20Libya");
  });

  it("never passes a non-https map link through", () => {
    expect(contactLinks({ map_url: "javascript:alert(1)" }).place).toBeNull();
    expect(contactLinks({ address: "Tripoli", map_url: "http://evil.test" }).place?.href).toContain("google.com/maps/search");
  });

  it("builds profile links from handles, in a fixed order", () => {
    const contact = contactLinks({ snapchat: "mycafe", instagram: "@my.cafe", tiktok: "my_cafe", facebook: "mycafe" });
    expect(contact.socials.map((s) => s.href)).toEqual([
      "https://www.instagram.com/my.cafe",
      "https://www.facebook.com/mycafe",
      "https://www.tiktok.com/@my_cafe",
      "https://www.snapchat.com/add/mycafe",
    ]);
  });

  it("accepts a full profile link only on that site", () => {
    expect(contactLinks({ instagram: "https://www.instagram.com/mycafe/" }).socials[0]?.href).toBe("https://www.instagram.com/mycafe/");
    expect(contactLinks({ instagram: "https://evil.test/instagram.com" }).socials).toEqual([]);
    expect(contactLinks({ facebook: "https://notfacebook.com/x" }).socials).toEqual([]);
    expect(contactLinks({ tiktok: "bad handle!" }).socials).toEqual([]);
  });
});

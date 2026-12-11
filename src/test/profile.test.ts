import { describe, it, expect } from "vitest";
import { profileSchema } from "@/lib/wholesale/profile";
describe("personal profile values", () => {
  it("keeps personal display name and avatar without business settings", () => {
    expect(
      profileSchema.parse({
        display_name: "  Adarsh  ",
        avatar_url: "https://example.com/avatar.jpg",
        business_name: "Must not enter profile",
      }),
    ).toEqual({ display_name: "Adarsh", avatar_url: "https://example.com/avatar.jpg" });
  });
  it("allows removing the avatar", () => {
    expect(profileSchema.parse({ display_name: "Adarsh", avatar_url: "" }).avatar_url).toBe("");
  });
  it("rejects unsafe avatar protocols", () => {
    expect(() =>
      profileSchema.parse({ display_name: "Adarsh", avatar_url: "javascript:alert(1)" }),
    ).toThrow();
  });
});

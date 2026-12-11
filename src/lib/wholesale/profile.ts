import { z } from "zod";
export const profileSchema = z.object({
  display_name: z.string().trim().max(100),
  avatar_url: z.union([
    z.literal(""),
    z
      .string()
      .url()
      .refine((value) => new URL(value).protocol === "https:", "Use an HTTPS image URL"),
  ]),
});
export type AccountProfile = { id: string; display_name: string; avatar_url: string };
export function initials(name: string) {
  return (
    name
      .trim()
      .split(/\s+/)
      .filter(Boolean)
      .slice(0, 2)
      .map((part) => part.charAt(0).toUpperCase())
      .join("") || "WM"
  );
}

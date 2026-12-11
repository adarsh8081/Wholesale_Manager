import { createFileRoute } from "@tanstack/react-router";
import { SignIn } from "@/components/wholesale/sign-in";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/auth")({
  head: () => pageHead("Sign in", "Sign in to your private Wholesale Manager business workspace."),
  component: SignIn,
});

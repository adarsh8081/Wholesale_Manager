import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/settings")({
  head: () =>
    pageHead(
      "Sample · Settings & backup",
      "Business details, billing preferences and backup exports.",
    ),
  component: () => <DemoWorkspace view="settings" />,
});

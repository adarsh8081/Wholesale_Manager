import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/")({
  head: () =>
    pageHead(
      "Sample · Overview",
      "Your wholesale business at a glance: sales, pending payments and inventory.",
    ),
  component: () => <DemoWorkspace view="dashboard" />,
});

import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/new-purchase")({
  head: () =>
    pageHead("Sample · New purchase", "Record purchased products and update stock and costs."),
  component: () => <DemoWorkspace view="new-purchase" />,
});

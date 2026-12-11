import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/new-bill")({
  head: () =>
    pageHead(
      "Sample · New bill",
      "Create a wholesale invoice with stock updates and payment tracking.",
    ),
  component: () => <DemoWorkspace view="new-bill" />,
});

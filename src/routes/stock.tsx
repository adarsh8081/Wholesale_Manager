import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/stock")({
  head: () =>
    pageHead(
      "Sample · Stock & products",
      "Manage products, prices, stock levels and reorder alerts.",
    ),
  component: () => <DemoWorkspace view="stock" />,
});

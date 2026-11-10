import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import { Footer } from "@/components/Footer";
import { Navbar } from "@/components/Navbar";

describe("Navbar, MobileNav, and Footer", () => {
  it("renders primary navigation links without exposing admin routes", () => {
    render(<Navbar />);

    expect(screen.getByRole("link", { name: /OKOA SEM/i })).toHaveAttribute(
      "href",
      "/"
    );
    expect(screen.getByRole("link", { name: "Features" })).toHaveAttribute(
      "href",
      "/features"
    );
    expect(screen.getByRole("link", { name: "How It Works" })).toHaveAttribute(
      "href",
      "/how-it-works"
    );
    expect(screen.getByRole("link", { name: "Download" })).toHaveAttribute(
      "href",
      "/download"
    );
    expect(screen.getByRole("link", { name: "Support" })).toHaveAttribute(
      "href",
      "/support"
    );

    const allLinks = screen.getAllByRole("link");
    for (const link of allLinks) {
      expect(link.getAttribute("href") ?? "").not.toContain("/admin");
    }
  });

  it("toggles mobile drawer with button and closes cleanly on Escape", async () => {
    const user = userEvent.setup();
    render(<Navbar />);

    const toggleButton = screen.getByRole("button", {
      name: /open navigation menu/i,
    });
    expect(toggleButton).toHaveAttribute("aria-expanded", "false");

    await user.click(toggleButton);
    expect(toggleButton).toHaveAttribute("aria-expanded", "true");
    expect(
      screen.getByRole("navigation", { name: /mobile navigation/i })
    ).toBeInTheDocument();

    await user.keyboard("{Escape}");
    expect(toggleButton).toHaveAttribute("aria-expanded", "false");
    expect(
      screen.queryByRole("navigation", { name: /mobile navigation/i })
    ).not.toBeInTheDocument();
  });

  it("renders required footer routes including Privacy Policy and Support", () => {
    render(<Footer />);

    for (const href of [
      "/",
      "/features",
      "/how-it-works",
      "/download",
      "/privacy",
      "/support",
    ]) {
      const match = screen
        .getAllByRole("link")
        .some((link) => link.getAttribute("href") === href);
      expect(match).toBe(true);
    }

    expect(screen.getByText(/com\.okoasem\.mobile/i)).toBeInTheDocument();
  });
});

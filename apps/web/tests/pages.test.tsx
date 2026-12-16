import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, describe, expect, it } from "vitest";
import HomePage from "@/app/page";
import FeaturesPage from "@/app/features/page";
import HowItWorksPage from "@/app/how-it-works/page";
import DownloadPage from "@/app/download/page";
import PrivacyPage from "@/app/privacy/page";
import SupportPage from "@/app/support/page";
import { APP_SCREENSHOT_SLOTS } from "@/config/screenshots";

describe("OKOA SEM Public Website Pages", () => {
  const originalEnv = { ...process.env };

  afterEach(() => {
    process.env = { ...originalEnv };
  });

  it("renders Homepage with hero CTAs, all 8 real screenshots, and working lightbox preview", async () => {
    const user = userEvent.setup();
    render(<HomePage />);

    expect(
      screen.getByRole("heading", { level: 1, name: /holds the line/i })
    ).toBeInTheDocument();
    expect(
      screen.getByRole("link", { name: /Explore Features/i })
    ).toHaveAttribute("href", "/features");
    expect(screen.getByText("8 / 8 Screenshots Ready")).toBeInTheDocument();

    for (const slot of APP_SCREENSHOT_SLOTS) {
      expect(screen.getAllByText(slot.title).length).toBeGreaterThanOrEqual(1);
    }

    const inspectFirstBtn = screen.getByRole("button", {
      name: /Inspect screenshot 1: Home \/ Dashboard/i,
    });
    await user.click(inspectFirstBtn);

    const dialog = screen.getByRole("dialog", {
      name: /Screenshot preview: Home \/ Dashboard/i,
    });
    expect(dialog).toBeInTheDocument();

    await user.click(
      screen.getByRole("button", { name: /Next screenshot/i })
    );
    expect(
      screen.getByRole("dialog", {
        name: /Screenshot preview: Task Scheduling/i,
      })
    ).toBeInTheDocument();

    await user.keyboard("{Escape}");
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
  });

  it("renders Features page with strict vs movement-gated task comparisons", () => {
    render(<FeaturesPage />);

    expect(
      screen.getByRole("heading", { level: 1, name: /real-world pressure/i })
    ).toBeInTheDocument();
    expect(screen.getByText("Application Restriction Task")).toBeInTheDocument();
    expect(screen.getByText("Movement + Restricted Apps Mode")).toBeInTheDocument();
  });

  it("renders How It Works page with onboarding steps and Android permission explanations", () => {
    render(<HowItWorksPage />);

    expect(
      screen.getByRole("heading", { level: 1, name: /install to completion/i })
    ).toBeInTheDocument();
    expect(screen.getByText("Accessibility Service")).toBeInTheDocument();
    expect(screen.getByText("Usage Access Monitoring")).toBeInTheDocument();
    expect(screen.getByText("Display Over Other Apps")).toBeInTheDocument();
  });

  it("renders the verified bundled APK when no runtime URL override is configured", () => {
    delete process.env.NEXT_PUBLIC_APK_DOWNLOAD_URL;
    render(
      <div onClick={(e) => e.preventDefault()}>
        <DownloadPage />
      </div>
    );

    expect(screen.getByText(/Official Release/i)).toBeInTheDocument();
    expect(
      screen.getByRole("link", { name: /Download OKOA SEM APK/i })
    ).toHaveAttribute("href", "/download/app-release.apk");
    expect(screen.getByText(/Android 7\.0 \(API 24\)\+/i)).toBeInTheDocument();
  });

  it("renders Download page with active download link when APK URL is configured", async () => {
    const user = userEvent.setup();
    process.env.NEXT_PUBLIC_APK_DOWNLOAD_URL =
      "https://releases.okoasem.app/okoa-sem-1.0.1.apk";
    process.env.NEXT_PUBLIC_APP_VERSION = "1.0.1";
    process.env.NEXT_PUBLIC_APK_SHA256 = "b".repeat(64);

    render(
      <div onClick={(e) => e.preventDefault()}>
        <DownloadPage />
      </div>
    );

    const downloadLink = screen.getByRole("link", {
      name: /Download OKOA SEM APK/i,
    });
    expect(downloadLink).toHaveAttribute(
      "href",
      "https://releases.okoasem.app/okoa-sem-1.0.1.apk"
    );

    await user.click(downloadLink);
    expect(screen.getByText(/Download started/i)).toBeInTheDocument();
  });

  it("renders Privacy page including the AndroidManifest permission audit disclosure", () => {
    render(<PrivacyPage />);

    expect(
      screen.getByRole("heading", { level: 1, name: /Privacy & Retention Notice/i })
    ).toBeInTheDocument();
    expect(
      screen.getByText(/ACCESS_COARSE_LOCATION and ACCESS_FINE_LOCATION/i)
    ).toBeInTheDocument();
  });

  it("renders Support page with interactive FAQ accordion", async () => {
    const user = userEvent.setup();
    render(<SupportPage />);

    const questionButtons = screen.getAllByRole("button");
    expect(questionButtons.length).toBeGreaterThanOrEqual(3);
    expect(questionButtons[0]).toHaveAttribute("aria-expanded", "true");
    expect(questionButtons[1]).toHaveAttribute("aria-expanded", "false");

    await user.click(questionButtons[1]);
    expect(questionButtons[1]).toHaveAttribute("aria-expanded", "true");
  });
});

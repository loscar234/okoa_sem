import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi, beforeEach } from "vitest";
import AdminLoginPage from "@/app/admin/login/page";
import AdminReportsPage from "@/app/admin/reports/page";
import { adminApi } from "@/lib/admin-api";

// Mock next/navigation
vi.mock("next/navigation", () => ({
  useRouter: () => ({
    replace: vi.fn(),
    push: vi.fn(),
  }),
  usePathname: () => "/admin",
  useParams: () => ({ id: "user-123" }),
}));

describe("OKOA SEM Admin Portal Client Tests", () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it("renders AdminLoginPage with required administrative controls and handles sign-in", async () => {
    const user = userEvent.setup();
    const loginSpy = vi.spyOn(adminApi, "login").mockResolvedValue({
      admin: { id: "admin-1", email: "admin@okoasem.app" },
    });

    render(<AdminLoginPage />);

    expect(
      screen.getByRole("heading", { name: /OKOA SEM Admin Console/i })
    ).toBeInTheDocument();

    const emailInput = screen.getByLabelText(/Administrator Email/i);
    const passwordInput = screen.getByLabelText(/Password/i);
    const submitBtn = screen.getByRole("button", { name: /Sign In to Admin Console/i });

    await user.type(emailInput, "admin@okoasem.app");
    await user.type(passwordInput, "SuperSecret123!");
    await user.click(submitBtn);

    expect(loginSpy).toHaveBeenCalledWith({
      email: "admin@okoasem.app",
      password: "SuperSecret123!",
    });
  });

  it("renders AdminReportsPage with all 6 telemetry report cards and export options", () => {
    render(<AdminReportsPage />);

    expect(
      screen.getByRole("heading", {
        name: /Excel Telemetry & Compliance Reports/i,
      })
    ).toBeInTheDocument();

    expect(screen.getByText("Comprehensive Executive Report")).toBeInTheDocument();
    expect(screen.getByText("User Directory & Account Status")).toBeInTheDocument();
    expect(screen.getByText("Tasks & Execution Audit")).toBeInTheDocument();
    expect(screen.getByText("Enforcement & Gating History")).toBeInTheDocument();
    expect(screen.getByText("Daraja Overrides Financial Ledger")).toBeInTheDocument();
    expect(screen.getByText("Device Synchronization Telemetry")).toBeInTheDocument();

    const downloadBtn = screen.getByRole("button", {
      name: /Download Selected Report \(\.xlsx\)/i,
    });
    expect(downloadBtn).toBeInTheDocument();
  });
});

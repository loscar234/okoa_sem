import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi, beforeEach } from "vitest";
import AdminLoginPage from "@/app/admin/login/page";
import AdminReportsPage from "@/app/admin/reports/page";
import AdminAuditLogsPage from "@/app/admin/audit-logs/page";
import AdminRestrictionsPage from "@/app/admin/restrictions/page";
import AdminUsersPage from "@/app/admin/users/page";
import { adminApi, normalizeAdminPage } from "@/lib/admin-api";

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

  it("normalizes the backend shared pagination envelope for admin lists", () => {
    const page = normalizeAdminPage({
      data: [{ id: "user-1" }],
      total: 1,
      page: 1,
      limit: 15,
      totalPages: 1,
    });

    expect(page).toEqual({
      items: [{ id: "user-1" }],
      meta: { total: 1, page: 1, limit: 15, totalPages: 1 },
    });
  });

  it("rejects malformed list responses instead of allowing a render crash", () => {
    expect(() => normalizeAdminPage({ total: 0 })).toThrow(
      "The server returned an invalid list response.",
    );
  });

  it("renders empty users, restrictions, and audit-log states without crashing", async () => {
    vi.spyOn(adminApi, "getUsers").mockResolvedValue({
      users: [],
      meta: { total: 0, page: 1, limit: 15, totalPages: 1 },
    });
    vi.spyOn(adminApi, "getRestrictions").mockResolvedValue({
      restrictions: [],
      meta: { total: 0, page: 1, limit: 15, totalPages: 1 },
    });
    vi.spyOn(adminApi, "getAuditLogs").mockResolvedValue({
      logs: [],
      meta: { total: 0, page: 1, limit: 15, totalPages: 1 },
    });

    const { unmount: unmountUsers } = render(<AdminUsersPage />);
    await waitFor(() => expect(screen.getByText(/No users matching/i)).toBeInTheDocument());
    unmountUsers();

    const { unmount: unmountRestrictions } = render(<AdminRestrictionsPage />);
    await waitFor(() => expect(screen.getByText(/No restriction events/i)).toBeInTheDocument());
    unmountRestrictions();

    render(<AdminAuditLogsPage />);
    await waitFor(() => expect(screen.getByText(/No audit records/i)).toBeInTheDocument());
  });
});

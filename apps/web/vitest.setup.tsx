/* eslint-disable @next/next/no-img-element */
import "@testing-library/jest-dom/vitest";
import React from "react";
import { vi } from "vitest";

vi.mock("next/image", () => ({
  default: function MockNextImage(
    props: React.ImgHTMLAttributes<HTMLImageElement> & {
      priority?: boolean;
      fill?: boolean;
    }
  ) {
    const { priority: _priority, fill: _fill, src, alt, ...rest } = props;
    void _priority;
    void _fill;
    return <img src={typeof src === "string" ? src : ""} alt={alt ?? ""} {...rest} />;
  },
}));

vi.mock("next/navigation", () => ({
  usePathname: () => "/",
  useRouter: () => ({
    push: vi.fn(),
    replace: vi.fn(),
    prefetch: vi.fn(),
  }),
}));

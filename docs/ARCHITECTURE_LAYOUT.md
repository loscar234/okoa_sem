# OKOA SEM - Directory Layout and Module Responsibilities

* **pps/mobile/**: Contains the Flutter application for UI and cross-platform logic.
  * **lib/features/**: Independent feature modules (e.g., scheduling, task enforcement).
  * **ndroid/**: Native Android/Kotlin integration layer for device-level restrictions and sensor reading.
* **pps/api/**: Contains the NestJS backend and PostgreSQL database interactions.
* **packages/**: Shared reusable code (only utilized when strictly necessary to avoid over-engineering).
* **docs/**: Product, architectural, and engineering documentation.

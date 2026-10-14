# OKOA SEM - Code Quality and Static Analysis Commands

This document outlines the required commands to ensure code quality across the OKOA SEM monorepo.

## 1. Flutter Mobile App (\pps/mobile/\)

*   **Format Code:** \lutter format --output=none --set-exit-if-changed .\
*   **Static Analysis:** \lutter analyze\
*   **Run Tests:** \lutter test\

## 2. NestJS Backend (\pps/api/\)

*(Requires \
pm install\ to be run first)*
*   **Format Code:** \
pm run format\ (Prettier)
*   **Lint Code:** \
pm run lint\ (ESLint)
*   **Type Check:** \
px tsc --noEmit\
*   **Run Tests:** \
pm run test\

## 3. Kotlin Android Enforcement (\pps/mobile/android/\)

*(Run from the \pps/mobile/android/\ directory)*
*   **Build Debug:** \.\gradlew.bat assembleDebug\
*   **Lint:** \.\gradlew.bat lintDebug\
*   **Unit Tests:** \.\gradlew.bat testDebugUnitTest\

**Policy:** All formatting violations must be corrected. Static analysis errors must be resolved. Do not ignore rules simply because AI generated the code.

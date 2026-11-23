#  TNET TRACK

**A centralized Training & Alumni Management System for THE NET, built with Flutter.**

TNET TRACK digitizes THE NET's student, trainer, and training-program records — replacing scattered spreadsheets and WhatsApp groups with a single role-based mobile app that tracks enrollment, attendance, success rates, certification, and an alumni network.

> Final-year project — Computer Science & Engineering, Institut Universitaire de la Côte (IUC), Douala.
> Built during an internship at **THE NET**, Douala.

---

## Table of Contents

- [Problem](#problem)
- [Solution](#solution)
- [User Roles](#user-roles)
- [Key Features](#key-features)
- [Tech Stack](#tech-stack)
- [Project Structure](#project-structure)
- [Screens](#screens)
- [Getting Started](#getting-started)
- [Firebase Setup](#firebase-setup)
- [Roadmap](#roadmap)
- [Author](#author)

---

## Problem

THE NET has trained hundreds of students over the years across Flutter/Mobile Dev, Web Full-Stack, AI, Digital Marketing, and Graphic Design — but has no centralized digital record of who was trained, when, by whom, or how successful each cohort was. Records live in spreadsheets, paper notebooks, and WhatsApp groups, making it impossible to easily answer questions like:

- How many students has THE NET trained in total, and in which years?
- What is the completion/success rate of each cohort, and how has it evolved?
- Which trainers taught which programs, and how effective have they been?
- Where are past students today, and can they be reconnected as alumni?

## Solution

**TNET TRACK** is a mobile-first Flutter application that centralizes every stage of a student's journey at THE NET — from discovering a training program, through enrollment and evaluation, to becoming a certified alumnus — while giving staff and trainers the tools to manage and analyze this data over time.

## User Roles

TNET TRACK is built around a role-based access control (RBAC) architecture with six user types:

| Role | Description |
|---|---|
| **Super Admin** | THE NET's director — full oversight, global analytics, account & program management |
| **Staff / Coordinator** | Manages enrollment, applications, announcements, and reports |
| **Trainer** | Manages assigned cohorts — attendance, materials, grading |
| **Student / Trainee** | Tracks personal progress, materials, announcements, certificate |
| **Prospective Student** (public, no login) | Browses trainings and applies |
| **Alumni** | Maintains a profile visible on the public alumni wall |

## Key Features

- 🔐 Role-based authentication and routing (Firebase Auth)
- 📋 Centralized student, trainer, and cohort records (Firestore)
- 📊 Success-rate analytics — completion trends by year, theme, and trainer
- 📝 Digital application & enrollment workflow (apply → review → assign)
- ✅ Attendance tracking per session
- 🎓 Automated certificate generation with QR verification
- 📢 Announcements targeted by track/cohort
- 👥 Alumni wall showcasing THE NET's track record
- 🌍 Built mobile-first for Cameroonian trainees and staff

## Tech Stack

| Layer | Choice |
|---|---|
| Framework | Flutter |
| State management | Riverpod |
| Routing | go_router |
| Backend | Firebase Auth + Firestore, Cloudinary for material files |
| Charts | fl_chart |
| Certificates | qr_flutter + PDF generation |
| Design | Designed in Claude Design, built with Claude Code |

## Project Structure

```
lib/
├── core/            # Theme, routing, constants, utils
├── shared/          # Reusable widgets & shared models
├── features/
│   ├── auth/        # Splash, Onboarding, Login, Sign-up, Role Redirect
│   ├── public/      # Browse Trainings, Program Detail, Apply, Confirmation
│   ├── student/     # Dashboard, Progress, Materials, Announcements, Certificate, Profile
│   ├── trainer/     # Dashboard, Roster, Attendance, Materials Upload, Grading
│   ├── staff/       # Dashboard, Applications Inbox, Registry, Assign Cohort, Announcements
│   ├── admin/       # Analytics, Trainer/Staff Mgmt, Programs Mgmt, Alumni Wall
│   └── shared_screens/ # Notifications, Settings
├── data/
│   ├── models/      # Student, Trainer, Cohort, Training, Attendance, Certificate, Application
│   ├── repositories/
│   └── services/    # Firebase Auth, Firestore, Cloudinary uploads
└── providers/       # Riverpod providers
```

## Screens

TNET TRACK ships 32 screens across 7 flows:

| Flow | Screens |
|---|---|
| A — Onboarding & Auth | Splash, Onboarding, Login, Sign-up, Role Redirect |
| B — Public / Prospective | Browse Trainings, Program Detail, Application Form, Confirmation |
| C — Student | Dashboard, My Progress, Materials, Announcements, Certificate, Profile |
| D — Trainer | Dashboard, Roster, Attendance, Materials Upload, Grading |
| E — Staff | Dashboard, Applications Inbox, Student Registry, Assign Cohort, Announcement Composer |
| F — Super Admin | Analytics Home, Trainer/Staff Management, Programs Management, Detailed Analytics, Alumni Wall |
| G — Shared | Notifications, Settings |

Design mockups are in [`/design`](./design) (exported from Claude Design).

## Getting Started

### Prerequisites
- Flutter SDK (3.x) — verify with `flutter doctor`
- A Firebase project (see [Firebase Setup](#firebase-setup))

### Installation

```bash
git clone https://github.com/<your-username>/tnet_track.git
cd tnet_track
flutter pub get
flutter run
```

## Firebase Setup

1. Create a project at [console.firebase.google.com](https://console.firebase.google.com)
2. Enable **Authentication** (Email/Password)
3. Enable **Cloud Firestore** (Storage is not used; materials upload to Cloudinary)
4. Download config files:
   - Android: `google-services.json` → `android/app/`
   - iOS: `GoogleService-Info.plist` → `ios/Runner/`
5. These files are git-ignored — never commit them with real credentials.

## Roadmap

- [x] Auth flow (Splash, Onboarding, Login, Sign-up, Role Redirect)
- [x] Public flow (Browse Trainings, Program Detail, Application, Confirmation)
- [ ] Student flow
- [ ] Trainer flow
- [ ] Staff flow
- [ ] Super Admin flow
- [ ] Certificate generation & QR verification
- [ ] Analytics dashboards

## Author

**Lancelot** — Computer Science & Engineering student, IUC Douala
Built during an internship at **THE NET**, Douala, Cameroon.

---

*This project was validated with THE NET's staff, trainers, and students/alumni through structured surveys before development began, to ensure the feature set reflects real stakeholder needs rather than assumptions.*

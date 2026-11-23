# Secure Document Review System — Comprehensive Specification

> ## AS-BUILT ADDENDUM (2026-11-23) — read this first
>
> Everything below this addendum is the ORIGINAL pre-build specification. It
> is kept for history and is NOT an accurate description of the shipped
> system. Where the spec and the code disagree, the code (and this addendum)
> wins.
>
> | Topic | Spec says | System actually is |
> |---|---|---|
> | Frontend | Vue 3 + TypeScript web app (§2, "no native apps needed") | Flutter/Dart mobile+desktop client (`client/`), talking to the Laravel backend as a cookie-session Inertia/JSON client; there is no Vue app |
> | Database | PostgreSQL 18 | PostgreSQL 16 (compose: `postgres:16-alpine`) |
> | Password hashing | Argon2id (where supported) | bcrypt, `BCRYPT_ROUNDS=12` (Laravel `hashed` cast) |
> | Web server | Nginx | Apache inside the app image (`php:8.4-apache`); Caddy 2 in the production overlay |
> | VPN | Not mentioned anywhere in 1,869 lines | A full WireGuard subsystem ships (below) |
> | Document statuses | §9's workflow uses a `REVISED` status that §9's own Allowed Status table omits | The status set in code is the table's set; `REVISED` was never implemented and the workflow text is wrong |
>
> **WireGuard subsystem (as built).** `App\Services\WireGuardService`
> generates per-device keypairs (plus preshared keys since 2026-11-23) and
> allocates /32 addresses from the VPN subnet; only the public key, the
> preshared key and the address are stored (`vpn_devices`), the client
> private key is shown exactly once at issuance and never stored.
> `VpnDeviceController` (admin issuance/revocation) and the self-service VPN
> endpoints let a signed-in user provision and connect their own device in
> one tap, and let an admin enable/disable a person's access with a single
> toggle; neither side ever handles keys, addresses or config files.
> `php artisan wg:export` prints the active `[Peer]` blocks and the host
> script `deploy/wg-sync-host.sh` (cron `--check` mode) applies them to the
> host's `wg0.conf` automatically within about a minute; the database is the
> only allocator and the only source of truth for peers.
>
> **Two behaviours the spec required that only landed with the fix batches:**
> a reviewed PDF now carries an explicit generation status, so a failed
> flatten can no longer be stored and served as if it were the reviewed
> artifact (spec §13); and document numbers come from a locked per-year
> counter, so concurrent submissions cannot collide or reuse a number
> (spec §14's concurrency concern).


## Table of Contents (Part 1)

1. [Product Definition](#1-product-definition)
2. [Technology Stack](#2-technology-stack)
3. [System Architecture](#3-system-architecture)
4. [Core Users and Roles](#4-core-users-and-roles)
5. [Categories](#5-categories)
6. [Departments](#6-departments)
7. [Category–Department Relationship Model](#7-categorydepartment-relationship-model)
8. [Database Design](#8-database-design)

---

## 1. Product Definition

This system is a **secure internal document submission and review platform** designed for government-style organizations. It is **not** a conventional file server or a basic CRUD application.

### Core Workflow

Multiple departments submit PDF documents to an administrator/reviewer. The administrator reviews submitted PDFs — primarily on a tablet using a stylus/pen — by **writing directly on the PDF** using handwritten annotations, highlighting, and other annotation tools.

### What Happens When the Administrator Saves a Review

1. The review annotations are saved.
2. A **reviewed PDF** is generated (a separate artifact).
3. The **original uploaded PDF remains immutable** — it is never modified.
4. The uploader receives an **in-app notification**.
5. The uploader can open the reviewed PDF and see the administrator's handwriting.
6. If changes are required, the uploader uploads a **new version**.
7. The uploader submits the new version for another review cycle.

### Critical Design Principle

> **There is NO "Approved" or "Rejected" workflow.**
>
> Never introduce approval/rejection terminology unless explicitly requested. The administrator reviews documents — they do not approve or reject them.

### Final Product Analogy

The application should behave like a **secure internal email-like document workflow**:

| Traditional Email | This System |
|---|---|
| Email messages | PDF documents are submitted |
| Text replies | Administrators write directly on PDFs |
| Approve / Reject | Administrators save reviews |
| Replace files | Every revision becomes a new immutable version |
| Email notifications | Secure in-app notifications |

The system must preserve the complete document history and maintain strong security boundaries around every document. It must be architected so the demo can later evolve into a **production deployment on privately owned servers** and private document-storage infrastructure.

---

## 2. Technology Stack

### Backend

| Component | Technology |
|---|---|
| Language | PHP 8.4 |
| Framework | Laravel 13 |
| Authentication | Laravel authentication / session / security facilities |
| Authorization | Laravel Policies and Gates |
| Notifications | Laravel Notifications |
| Background Jobs | Laravel Queues |
| File Storage | Laravel Filesystem (private, non-public) |
| Validation | Laravel validation + Form Requests |
| Encryption | Laravel encryption where appropriate |
| Password Hashing | Argon2id (where supported) |

### Frontend

| Component | Technology |
|---|---|
| Framework | Vue 3 |
| Language | TypeScript (strict) |
| SPA Bridge | Inertia.js |
| CSS | Tailwind CSS |
| Build Tool | Vite |

### Database & Caching

| Component | Technology |
|---|---|
| Primary Database | PostgreSQL 18 |
| Cache / Queue / Rate Limiting | Redis |

### PDF

| Component | Technology |
|---|---|
| Browser-side Rendering | PDF.js |
| Annotation | Custom Pointer Events annotation layer |
| Server-side Processing | Dedicated worker/container (qpdf or appropriate libraries) |
| Malware Scanning | ClamAV (initial); dedicated scanning/CDR solution later |

### Infrastructure

| Component | Technology |
|---|---|
| Containerization | Docker + Docker Compose (development/demo) |
| Web Server / Reverse Proxy | Nginx |
| OS (Production) | Linux |
| File Storage | Separate private file server (production) |
| Backups | Separate backup storage (production) |

### Why This Stack?

- **Laravel** — its authentication, authorization/policies, rate limiting, encryption, hashing, queues, notifications, filesystem abstraction, and session security are already integrated.
- **Inertia.js** — provides SPA-like experience while keeping Laravel as the primary backend.
- **Vue 3 + TypeScript** — type safety pays off because the PDF annotation system and document state machine will become complicated.
- **No native apps needed** — a responsive web application is considerably easier to deploy and maintain for an internal government-style system.
- **No microservices, Kubernetes, React Native, or separate Node.js backend** — they add operational complexity without solving the core problem.

---

## 3. System Architecture

### High-Level Architecture

```text
                         USERS
                           │
              HTTPS / TLS 1.3
                           │
                           ▼
                 ┌─────────────────┐
                 │ Reverse Proxy   │
                 │ Nginx / Caddy   │
                 └────────┬────────┘
                          │
                          ▼
                 ┌─────────────────┐
                 │ Laravel App     │
                 │ PHP 8.4         │
                 │ Inertia + Vue   │
                 └──────┬──────┬───┘
                        │      │
              ┌─────────┘      └─────────┐
              ▼                          ▼
       ┌──────────────┐           ┌──────────────┐
       │ PostgreSQL   │           │    Redis     │
       │ Database     │           │ Queue/Cache  │
       └──────────────┘           └──────────────┘
              │                          │
              │ metadata                 ▼
              │                        Queue
              ▼                          │
       ┌─────────────────────────────────┤
       │ Private Document Storage        │
       │                                 ▼
       │ Original PDFs              PDF Worker
       │ Reviewed PDFs                   │
       │ Document versions               ▼
       └────────────────┬───────────  ClamAV
                        │
                        ▼
                 Backup Storage
```

### Docker Compose Services (Development/Demo)

```yaml
services:
  app:        # Laravel application
  nginx:      # Reverse proxy
  postgres:   # PostgreSQL database
  redis:      # Cache, queues, rate limiting
  pdf-worker: # Dedicated PDF processing worker
  clamav:     # Antivirus scanning
```

### Production Storage Architecture

```text
Application Server
        │
        │ private network
        ▼
Document Storage Server
        │
        ▼
Backup Server
```

For stronger isolation:

```text
Internet → Reverse Proxy → Application VLAN → Storage VLAN
```

The application server must never expose the storage server directly to users. Only the application/service account should access document storage.

### Frontend Architecture

```text
resources/js/
├── components/
│   ├── ui/
│   ├── document/
│   ├── pdf/
│   ├── notification/
│   └── admin/
├── layouts/
│   ├── AuthenticatedLayout.vue
│   ├── AdminLayout.vue
│   └── UploaderLayout.vue
├── pages/
│   ├── Dashboard.vue
│   ├── Inbox.vue
│   ├── Documents/
│   ├── Notifications.vue
│   └── Admin/
├── composables/
│   ├── usePdfViewer.ts
│   ├── usePdfAnnotation.ts
│   └── useNotifications.ts
└── types/
```

---

## 4. Core Users and Roles

The initial system has **two primary roles**.

### Administrator / Reviewer

**CAN:**

- See submitted documents
- See documents grouped/filterable by category
- See submitting department
- Open documents
- Review PDFs
- Write directly on PDFs (pen, highlighter)
- Erase annotations
- Use undo/redo
- Save reviews
- Receive submission notifications
- See document/version history
- See audit history (according to permissions)

**CANNOT:**

- Approve documents
- Reject documents
- Edit the uploader's original PDF
- Overwrite original versions
- Alter original uploaded PDFs

### Department Uploader

**CAN:**

- Belong to one department
- Create documents
- Upload PDFs
- Save drafts
- Edit draft metadata/files
- Submit documents
- Receive review notifications
- Open reviewed PDFs
- Upload new versions
- Resubmit documents
- View document history
- View review history

**CANNOT:**

- Access another department's documents (unless explicitly authorized by a future role/permission)
- Change `department_id` to another department through a manipulated request
- Review documents
- Modify submitted versions

> **Important:** The server determines the uploader's department from their authenticated account and enforces the policy. The department is NOT selected during upload — it comes automatically from the logged-in user.

---

## 5. Categories

### Initial Categories

| Name | Code | Sort Order |
|---|---|---|
| Urgent | URGENT | 1 |
| Medium | MEDIUM | 2 |
| Normal | NORMAL | 3 |

### Design Rules

- Categories are **database records**, NOT hard-coded application constants.
- Never hard-code `Urgent`, `Medium`, `Normal` into frontend logic.
- Administrators must be able to add categories (e.g., `Critical`, `Low`).
- The system architecture must **not require code changes or database migrations** to add a category.
- Use **soft deactivation** rather than destructive deletion (preserves historical records).

### Category Schema

```text
categories
──────────
id
name
code
sort_order
is_active
created_at
updated_at
```

### Example: Adding a Category

When an administrator adds `Critical`:

```text
categories
└── Critical (new record)
```

The system automatically displays all existing departments under `Critical`. No migration is required.

---

## 6. Departments

### Initial Departments

- Finance
- Human Resources
- Information Technology
- Administration
- Planning

### Design Rules

- Departments are **database records**, NOT hard-coded application constants.
- Administrators must be able to add departments.
- When a new department is created, it **automatically becomes available under every active category**.
- Use active/inactive state instead of destructive deletion.

### Department Schema

```text
departments
───────────
id
name
code
sort_order
is_active
created_at
updated_at
```

### Example: Adding a Department

When an administrator adds `Legal Department`:

```text
departments
└── Legal Department (new record)
```

All categories automatically show `Legal Department`. No migration is needed.

---

## 7. Category–Department Relationship Model

### Critical Design Decision

> **Do NOT create separate join tables** such as `urgent_departments`, `medium_departments`, `normal_departments`.
>
> The relationship is **implicit** through `document.category_id` + `document.department_id`.

### How It Works

Categories and departments are **independent master data**. The UI dynamically generates the cross-product:

```text
URGENT                         MEDIUM                        NORMAL
├── Finance                    ├── Finance                   ├── Finance
├── HR                         ├── HR                        ├── HR
├── IT                         ├── IT                        ├── IT
└── Administration             └── Administration            └── Administration
```

A document simply belongs to **one category** and **one department**:

```text
Budget Report.pdf
│
├── Department: Finance
├── Category: Urgent
├── Status: Under Review
└── Version: 2
```

### What Happens When You Add a Department?

Only create one row in `departments`. The application automatically displays the new department under every category. **No database migration necessary.**

### What Happens When You Add a Category?

Only create one row in `categories`. All active departments automatically appear under it. **No migration required.**

### Important Naming Distinction

These are **database classifications**, not "folders":

| Classification | Meaning |
|---|---|
| Department | Who submitted it? |
| Category | How is it prioritized? |
| Document | What was submitted? |

---

## 8. Database Design

### Required Tables

| Table | Purpose |
|---|---|
| `users` | User accounts |
| `departments` | Department master data |
| `categories` | Category/priority master data |
| `documents` | Document metadata |
| `document_versions` | Uploaded PDF versions |
| `document_reviews` | Review records with reviewed PDFs |
| `review_annotations` | Individual annotation data |
| `notifications` | In-app notifications |
| `audit_logs` | Security and activity audit trail |
| `sessions` | Laravel session storage |
| `failed_jobs` | Laravel failed queue jobs |

### Core Relationships

```text
users
  ├── department_id
  └── documents (uploader)

documents
  ├── department_id → departments
  ├── category_id → categories
  ├── uploader_id → users
  └── document_versions

document_versions
  ├── document_id → documents
  ├── original file (immutable)
  └── review_annotations

document_reviews
  ├── reviewer_id → users
  ├── document_version_id → document_versions
  └── reviewed PDF file

notifications
  └── user_id → users

audit_logs
  └── user_id → users
```

### Document Schema

```text
documents:
  id
  document_number        (e.g., DOC-2026-000184)
  title
  department_id          (FK → departments)
  category_id            (FK → categories)
  uploader_id            (FK → users)
  status                 (DRAFT | SUBMITTED | UNDER_REVIEW | REVIEWED)
  current_version_id     (FK → document_versions)
  created_at
  updated_at
  submitted_at
```

**Indexes on:** `department_id`, `category_id`, `status`, `uploader_id`, `submitted_at`, `created_at`

### Document Version Schema

```text
document_versions:
  id
  document_id            (FK → documents)
  version_number
  original_filename      (metadata only — NOT used as storage path)
  storage_path           (generated random name)
  mime_type
  file_size
  sha256_hash
  uploaded_by            (FK → users)
  uploaded_at
  submitted_at
```

### Review Schema

```text
document_reviews:
  id
  document_id            (FK → documents)
  document_version_id    (FK → document_versions)
  reviewer_id            (FK → users)
  reviewed_pdf_path
  reviewed_pdf_hash      (SHA-256)
  annotation_count
  started_at
  saved_at
```

### Document Number Format

- Human-readable: `DOC-2026-000184`
- Do NOT rely on database auto-increment IDs as the public identifier
- Use UUID/ULID internally/publicly where appropriate
- Document numbers must be unique

### UUID for Public URLs

Use UUID/ULID identifiers rather than sequential IDs for public-facing URLs:

```text
# Bad — allows trivial enumeration
/documents/184

# Good — reduces enumeration risk
/documents/01K...
```

> This is NOT a replacement for authorization — authorization remains mandatory.

# Part 2 — Document Lifecycle, PDF Review System, and User Experience

## Table of Contents (Part 2)

9. [Document Lifecycle](#9-document-lifecycle)
10. [Document Versioning](#10-document-versioning)
11. [PDF Review Interface](#11-pdf-review-interface)
12. [PDF Annotation Architecture](#12-pdf-annotation-architecture)
13. [Saving a Review](#13-saving-a-review)
14. [Review Concurrency](#14-review-concurrency)
15. [Notifications](#15-notifications)
16. [Uploader Experience (UI)](#16-uploader-experience-ui)
17. [Admin Inbox (UI)](#17-admin-inbox-ui)
18. [Tablet Admin UX](#18-tablet-admin-ux)
19. [Government-Style UI Guidelines](#19-government-style-ui-guidelines)
20. [Admin Management Screen](#20-admin-management-screen)

---

## 9. Document Lifecycle

### Allowed Status Values

| Status | Description |
|---|---|
| `DRAFT` | Created by uploader, not yet submitted |
| `SUBMITTED` | Sent to administrator for review |
| `UNDER_REVIEW` | Administrator has opened and is reviewing |
| `REVIEWED` | Administrator has saved their review |

### Forbidden Status Values

> **Do NOT use:** `APPROVED`, `REJECTED`

### Primary Workflow

```text
DRAFT → SUBMITTED → UNDER_REVIEW → REVIEWED
```

### Revision Workflow

After `REVIEWED`, the uploader may create a new version and submit again:

```text
Version 1:
  DRAFT → SUBMITTED → UNDER_REVIEW → REVIEWED

Version 2:
  REVISED → SUBMITTED → UNDER_REVIEW → REVIEWED
```

Do not create unnecessary status values when document versioning can represent the event.

---

## 10. Document Versioning

### Hard Rule: Original Documents Must Never Be Overwritten

Every uploaded PDF creates a **document version**. Every review creates a separate **reviewed artifact**.

### Version Structure Example

```text
DOC-2026-000184
│
├── Version 1
│   ├── original.pdf          (immutable)
│   ├── SHA-256 hash
│   └── Review 1
│       ├── annotations data
│       ├── reviewed.pdf      (flattened annotations)
│       └── SHA-256 hash
│
├── Version 2
│   ├── revised.pdf           (uploader's corrected version, immutable)
│   ├── SHA-256 hash
│   └── Review 2
│       ├── annotations data
│       ├── reviewed.pdf      (flattened annotations)
│       └── SHA-256 hash
│
└── ... (more versions as needed)
```

### Never Do This

```text
original.pdf → modify → save    ← WRONG
```

### Always Do This

```text
original.pdf → immutable (never touched)
reviewed.pdf → new artifact (separate file)
```

### Each Version Must Retain

- Version number
- Original filename (metadata only)
- Stored filename (randomly generated)
- Storage path
- MIME type
- File size
- SHA-256 hash
- Uploader
- Upload timestamp
- Submission timestamp
- Review information

Previous versions must remain accessible according to authorization and retention policy.

---

## 11. PDF Review Interface

> The administrator's review interface is the **most important interface** in the application.

### Target Devices

- 10–13 inch tablets (primary)
- Touch input
- Active stylus/pen (primary input method)
- Must also work in portrait mode

### Required Interface Elements

| Element | Purpose |
|---|---|
| Document title | Display |
| Document number | Display |
| Department | Display |
| Category | Display |
| Version | Display |
| Page navigation | Navigate multi-page PDFs |
| Zoom | Scale the PDF view |
| Fullscreen | Maximize review area |
| Pen | Handwriting tool |
| Highlighter | Highlight sections |
| Eraser | Remove annotations |
| Undo | Undo last action |
| Redo | Redo undone action |
| Save Review | Persist the review |

> **Do NOT add a text-based review comment box as the primary review mechanism.** The administrator's review is written directly on the PDF.

---

## 12. PDF Annotation Architecture

### Layer Architecture

```text
┌────────────────────────────┐
│ Annotation Layer           │  ← pen strokes, highlights
├────────────────────────────┤
│ PDF.js text/render layer   │
├────────────────────────────┤
│ PDF page                   │
└────────────────────────────┘
```

> **Critical:** Do NOT draw directly into the PDF canvas. Maintain a separate annotation layer over the rendered document. The administrator *thinks* they're drawing on the PDF, but technically you maintain an annotation layer over the rendered document.

### Pointer Input Support

| Input Type | Priority |
|---|---|
| `pointerType = pen` | Highest (primary workflow) |
| `pointerType = touch` | Medium |
| `pointerType = mouse` | Lowest |

### Required Annotation Tools

- **Pen** — freehand drawing/writing
- **Highlighter** — semi-transparent highlighting
- **Eraser** — remove annotations
- **Undo** — undo last action
- **Redo** — redo undone action

### Annotation Data Model

Each annotation should contain:

| Field | Description |
|---|---|
| `document_version_id` | Which version is being annotated |
| `page_number` | PDF page number |
| `x` / `y` coordinates | Position on the page |
| `width` / `height` | Dimensions (where applicable) |
| `stroke_points` | Array of drawing points |
| `pressure` | Stylus pressure (where available) |
| `color` | Stroke/highlight color |
| `thickness` | Line thickness |
| `annotation_type` | pen / highlighter / eraser |
| `created_at` | Timestamp |
| `reviewer_id` | Who created the annotation |

### Coordinate System Requirement

The annotation layer must track **PDF page coordinates**, not screen coordinates, so annotations remain correctly positioned after:

- Zoom
- Resize
- Orientation changes
- Different screen resolutions

---

## 13. Saving a Review

When the administrator clicks **"Save Review"**, the following must happen in order:

| Step | Action |
|---|---|
| 1 | Validate authorization |
| 2 | Verify the document version has not changed (concurrency check) |
| 3 | Save annotation data to database |
| 4 | Generate a reviewed PDF |
| 5 | Flatten annotations into the generated PDF |
| 6 | Calculate SHA-256 hash of the reviewed PDF |
| 7 | Store reviewed PDF privately |
| 8 | Create review record in database |
| 9 | Update document status to `REVIEWED` |
| 10 | Create notification for uploader |
| 11 | Record audit event |
| 12 | Return success to the UI |

### Requirements

- The **original PDF must remain unchanged**.
- The reviewed PDF must contain the handwritten annotations **visibly within the PDF**.
- The reviewed PDF must **work when downloaded and opened outside the application** (standalone PDF with flattened annotations).

### Server-Side Generation Flow

```text
PDF + annotations
        ↓
server-side processing
        ↓
reviewed PDF (new artifact)
```

---

## 14. Review Concurrency

Prevent two administrators from accidentally overwriting each other's review.

### When Opening a Document for Review

- Record reviewer
- Record review start time
- Optionally implement a short review lock

### When Saving

- Verify the version is still the same
- Reject or warn if another review has changed it
- **Never silently overwrite another review**

Use database transactions for critical state changes.

---

## 15. Notifications

### Notification Schema

| Field | Description |
|---|---|
| `id` | Unique identifier |
| `recipient` | User who receives the notification |
| `document` | Related document |
| `document_version` | Specific version |
| `type` | Notification type |
| `title` | Notification title |
| `message` | Notification body |
| `is_read` | Read/unread status |
| `read_at` | When it was read |
| `created_at` | When it was created |

### Notification Types

| Type | Trigger |
|---|---|
| `DOCUMENT_SUBMITTED` | Uploader submits a document |
| `DOCUMENT_REVIEWED` | Administrator saves a review |
| `NEW_VERSION_SUBMITTED` | Uploader submits a revised version |

### Display Requirements

- Notifications are **separate from document status**
- Unread notifications must be **visually highlighted** (similar to unread email)
- Each notification links to the relevant reviewed document/version
- Support: unread, read, timestamp, document reference

---

## 16. Uploader Experience (UI)

### Responsiveness

The uploader dashboard must be **fully responsive**:
- Desktop ✓
- Laptop ✓
- Tablet ✓
- Mobile ✓

### Navigation

- Dashboard
- My Documents
- Notifications
- Drafts
- Review History
- Profile

### Document List Display

| Column | Example |
|---|---|
| Document Number | DOC-2026-000184 |
| Title | Budget Report.pdf |
| Category | URGENT |
| Status | REVIEWED |
| Version | Version 2 |
| Last Updated | 2026-08-19 |
| Review Availability | Available |

### Department User Document View

A department user should **only see documents belonging to their department**:

```text
Finance User — My Documents

├── Urgent
│   ├── Budget Report.pdf
│   └── Procurement.pdf
│
├── Medium
│   └── Monthly Report.pdf
│
└── Normal
    └── Finance Activity.pdf
```

### Upload Form

```text
New Document

Document Title
[____________________________]

Category
[ Urgent ▼ ]

PDF File
[ Choose PDF ]

[ Save Draft ]       [ Send ]
```

> **The department is NOT selected** — it comes automatically from the authenticated user's account.

### After Review

- The uploader can open the reviewed PDF
- If changes are required, they upload a **new version**
- They do NOT edit the administrator's reviewed PDF

---

## 17. Admin Inbox (UI)

The admin inbox is the **primary work area**.

### Category Filtering (Dynamically Loaded)

```text
[ All ] [ Urgent ] [ Medium ] [ Normal ]
```

### Department Filtering

```text
[ All Departments ▼ ]
  Finance
  HR
  IT
  Administration
  Planning
```

### Inbox Layout

```text
┌──────────────────────────────────────────────┐
│ Inbox                                        │
├──────────────────────────────────────────────┤
│                                              │
│ URGENT                         4 documents   │
│                                              │
│ Finance       Budget Report.pdf       NEW    │
│ HR            Staff Report.pdf        NEW    │
│ IT            Server Report.pdf       REVIEW │
│                                              │
├──────────────────────────────────────────────┤
│                                              │
│ MEDIUM                        12 documents   │
│                                              │
│ Finance       Monthly Report.pdf      NEW    │
│ IT            Network Report.pdf      READ   │
│                                              │
├──────────────────────────────────────────────┤
│                                              │
│ NORMAL                        21 documents   │
│                                              │
│ HR            Staff List.pdf          NEW    │
│                                              │
└──────────────────────────────────────────────┘
```

### Visual Distinction Requirements

Documents must visually distinguish:

| State | Visual Treatment |
|---|---|
| Unread | Bold title, stronger row, unread indicator |
| Read | Normal weight |
| Under Review | Review-in-progress indicator |
| Reviewed | Completed indicator |

> Unread submissions should be visually similar to **unread emails** (bold, highlighted).

---

## 18. Tablet Admin UX

### Primary Target

```text
10–13 inch tablet | Landscape | Stylus + Touch | Wi-Fi
```

### Target Layout (Landscape)

```text
┌─────────────┬──────────────────────────┬──────────┐
│ Document /  │                          │ Review   │
│ Review      │    PDF Viewer            │ Controls │
│ Queue       │                          │          │
│ (Left)      │    (Center)              │ (Right / │
│             │                          │  Bottom) │
└─────────────┴──────────────────────────┴──────────┘
```

### Primary Workflow

```text
Inbox → Open document → Write on PDF → Save Review → Next document
```

The administrator should **not** need to navigate through multiple pages to review a document.

### UX Requirements

- **Large touch targets** — no tiny icons for important controls
- **No hover reliance** — everything must work with touch/pen
- **Portrait mode support** — switch to vertical layout
- The admin should be able to do almost everything with the pen: open, scroll, zoom, write, highlight, erase, change page, save

---

## 19. Government-Style UI Guidelines

### Avoid

- Excessive gradients
- Glassmorphism
- Oversized rounded cards
- Unnecessary animations
- Decorative illustrations
- Consumer-social-media aesthetics
- Floating glass effects

### Prefer

- **High contrast**
- **Clear typography**
- **Structured tables**
- **Borders**
- **Restrained colors**
- **Clear hierarchy**
- **Compact navigation**
- **Obvious status indicators**
- **Accessibility**
- **Minimal animation**

### Design Feel

The system should feel **authoritative, stable, and boring — in a good way**. Like an official internal government document portal:

```text
┌─────────────────────────────────────────────┐
│ Organization Name                           │
│ Document Management System                  │
├─────────────────────────────────────────────┤
│                                             │
│ Clear tables                                │
│ Strong hierarchy                            │
│ Compact navigation                          │
│ High contrast                               │
│ Clear statuses                              │
│ Minimal animation                           │
│                                             │
└─────────────────────────────────────────────┘
```

---

## 20. Admin Management Screen

Administrators get two separate management sections for categories and departments:

```text
System Administration

├── Categories
│
│   ┌──────────────────────────────────────────────┐
│   │ Name       Code       Order     Status       │
│   ├──────────────────────────────────────────────┤
│   │ Urgent     URGENT       1      Active        │
│   │ Medium     MEDIUM       2      Active        │
│   │ Normal     NORMAL       3      Active        │
│   └──────────────────────────────────────────────┘
│
│   [+ Add Category]
│
└── Departments

    ┌──────────────────────────────────────────────┐
    │ Name          Code       Status               │
    ├──────────────────────────────────────────────┤
    │ Finance       FIN        Active               │
    │ HR            HR         Active               │
    │ IT            IT         Active               │
    └──────────────────────────────────────────────┘

    [+ Add Department]
```

### Soft Deactivation (Not Deletion)

For a government document system, use **soft deactivation**, not deletion:

- If `Planning Department` is no longer active → set `Status: Inactive`
- Existing documents remain associated with it
- New documents simply cannot be submitted by that department
- Likewise, if `Urgent` is no longer used, deactivate it rather than deleting it
- **This preserves historical records**

# Part 3 — Security, Testing, Development Phases, and Demo

## Table of Contents (Part 3)

21. [Upload Security](#21-upload-security)
22. [Private File Storage and Access](#22-private-file-storage-and-access)
23. [Document Hashing](#23-document-hashing)
24. [Authentication Security](#24-authentication-security)
25. [Session Security](#25-session-security)
26. [Authorization Model](#26-authorization-model)
27. [IDOR / BOLA Protection](#27-idor--bola-protection)
28. [CSRF, XSS, and Injection Protection](#28-csrf-xss-and-injection-protection)
29. [Rate Limiting](#29-rate-limiting)
30. [PDF Processing Security](#30-pdf-processing-security)
31. [Malware Scanning](#31-malware-scanning)
32. [Storage Security](#32-storage-security)
33. [Encryption](#33-encryption)
34. [Redis Usage](#34-redis-usage)
35. [Audit Logging](#35-audit-logging)
36. [Backups](#36-backups)
37. [Logging and Monitoring](#37-logging-and-monitoring)
38. [Error Handling](#38-error-handling)
39. [Testing Requirements](#39-testing-requirements)
40. [Coding Standards](#40-coding-standards)
41. [Development Phases](#41-development-phases)
42. [Seed Data](#42-seed-data)
43. [Demo Scenario](#43-demo-scenario)
44. [Definition of Done](#44-definition-of-done)

---

## 21. Upload Security

> PDF uploads are **untrusted input**.

### Never Trust

- Original filename
- Extension (client-provided)
- Client MIME type (`Content-Type` header)
- Browser
- Client-provided metadata

### Validation Pipeline (In Order)

| Step | Check |
|---|---|
| 1 | Authentication |
| 2 | Authorization |
| 3 | File size limit |
| 4 | Extension check |
| 5 | Detected MIME type (server-side) |
| 6 | PDF file signature / magic bytes |
| 7 | PDF parser validity |
| 8 | Malware scan |
| 9 | Generate storage filename |
| 10 | SHA-256 hash |

### Upload Flow

```text
User Upload
     │
     ▼
Temporary Quarantine
     │
     ▼
Validate size
     │
     ▼
Validate PDF signature
     │
     ▼
Validate MIME
     │
     ▼
PDF parser validation
     │
     ▼
Antivirus scan
     │
     ▼
Optional CDR (Content Disarm & Reconstruction)
     │
     ▼
SHA-256 hash
     │
     ▼
Move to private storage
     │
     ▼
Database record
```

### Rules

- **Never** place uploaded files in a public web directory
- **Never** place untrusted uploads directly into permanent storage
- Generate **random storage names** (UUID-based)
- Do **not** use user-controlled filenames as storage paths
- Prevent **path traversal**
- Use a **quarantine area** for newly uploaded files

---

## 22. Private File Storage and Access

### Hard Rule

Documents must **NOT** be directly accessible through public URLs.

```text
# WRONG — never expose this
/storage/documents/file.pdf

# CORRECT — use authorized application endpoints
GET /documents/{document}/versions/{version}/view
```

### Authorization Check Flow

```text
Request → authenticated? → authorized? →
document belongs to accessible department? →
document version accessible? → stream file
```

The user **never receives** the actual storage path.

### Physical Storage Layout

```text
/private-storage/
└── documents/
    └── 2026/
        └── 08/
            └── 01/
                └── UUID/
                    ├── original.pdf
                    └── reviewed/
                        └── review-UUID.pdf
```

The original filename is stored in PostgreSQL as **metadata only** — it is never used as the physical filename.

---

## 23. Document Hashing

### Every PDF Gets a SHA-256 Hash

When a PDF enters the system:

```text
SHA-256(original PDF) → stored as sha256_hash
```

When a reviewed PDF is generated:

```text
SHA-256(reviewed PDF) → stored as reviewed_pdf_hash
```

### Result

```text
Original SHA-256  →  proves original hasn't been tampered with
Reviewed SHA-256  →  proves reviewed version hasn't been tampered with
```

This allows detection of unexpected modifications.

---

## 24. Authentication Security

### Requirements

| Feature | Details |
|---|---|
| Password hashing | Argon2id (where supported) |
| Password policy | Strong passwords required |
| Login throttling | Rate-limited login attempts |
| Administrator auth | MFA / WebAuthn / Passkeys |
| Session | Secure, with regeneration |
| Cookies | Secure, HttpOnly, SameSite |
| Transport | HTTPS only |

### Rules

- Use Laravel's established authentication mechanisms
- Do **NOT** implement custom password hashing
- Do **NOT** build your own session system
- Use the framework's security primitives
- Prefer WebAuthn/passkeys for administrator authentication when practical

---

## 25. Session Security

### Required Settings

| Setting | Value |
|---|---|
| Secure cookies | Yes |
| HttpOnly | Yes |
| SameSite | Strict or Lax |
| HTTPS-only | Yes |
| Session regeneration | On login |
| Session expiration | Configured |
| Idle timeout | Admin: 15–30 min; Uploader: configurable |
| Concurrent-session management | Implemented |

### Future Enhancement

A **Lock Screen** for the administrator tablet — useful if the tablet is physically shared.

---

## 26. Authorization Model

### Use Laravel Policies — Not Role Checks Everywhere

```text
# WRONG
if user.role == 'admin'

# CORRECT — use Policies
DocumentPolicy
├── view()
├── upload()
├── update()
├── submit()
├── review()
├── download()
└── createVersion()
```

### Role-Based Access

| Rule | Enforcement |
|---|---|
| Uploader: own department documents only | Policy |
| Uploader: cannot review | Policy |
| Uploader: cannot modify submitted versions | Policy |
| Uploader: cannot access other departments | Policy |
| Admin: can review submitted documents | Policy |
| Admin: can view authorized documents | Policy |
| Admin: cannot alter original PDFs | Policy |

### Critical Principle

> The UI should **never** be considered the security boundary. Even if someone manually calls `GET /documents/123`, the server must perform authorization.

---

## 27. IDOR / BOLA Protection

### Rule

> Never assume that knowing an identifier gives access.

This must **fail** with 403 Forbidden:

```text
GET /documents/{another_department_document}
```

…unless the authenticated user is authorized.

### Required Checks

Use authorization checks on **every**:
- Document endpoint
- Version endpoint
- Review endpoint
- Notification endpoint
- File download endpoint

---

## 28. CSRF, XSS, and Injection Protection

### Protection Required Against

| Vulnerability | Mitigation |
|---|---|
| CSRF | Laravel CSRF tokens |
| XSS | Escape all rendered user content |
| SQL Injection | Use Eloquent / prepared statements |
| Path Traversal | Validate and sanitize all paths |
| IDOR | Authorization on every endpoint |
| SSRF | Validate external requests |
| Command Injection | Avoid shell execution; use safe process APIs |
| File Upload vulns | Full validation pipeline (Section 21) |

### Content Treatment

Treat ALL of the following as **untrusted input**:
- Filenames
- Titles
- Department names
- Notes
- Metadata
- Notification content
- Uploaded document metadata

Do **not** render arbitrary HTML from uploaded document metadata.

---

## 29. Rate Limiting

### Rate-Limit These Endpoints (At Minimum)

- Login
- Password reset
- Upload
- Document submission
- Notification endpoints
- Sensitive administrative operations
- PDF processing requests

Use **Redis-backed** rate limiting where appropriate.

---

## 30. PDF Processing Security

### Isolate PDF Processing

Do NOT perform heavy PDF processing directly in the main request.

```text
Laravel
   │
   │ Queue
   ▼
PDF Worker (separate container)
   │
   ├── Validate
   ├── Render
   ├── Flatten annotations
   └── Generate preview
```

### Worker Security Constraints

| Constraint | Value |
|---|---|
| User | Non-root |
| Filesystem | Restricted permissions |
| CPU/Memory | Limited |
| Execution time | Limited |
| Network | Minimal access |
| Database | No superuser |
| Files | Process only quarantined/authorized |

### Rules

- Never pass untrusted PDF-derived strings directly into shell commands
- Avoid shell execution where possible
- If external PDF tools are required, use safe process APIs with **argument arrays** rather than shell interpolation
- If the PDF processor is compromised, the **blast radius must be small**

---

## 31. Malware Scanning

### Implementation

| Environment | Solution |
|---|---|
| Demo / Development | ClamAV container/service |
| Production | Organization-approved antivirus + CDR if required |

### Document Security States

| State | Meaning |
|---|---|
| `QUARANTINED` | Just uploaded, pending scan |
| `SCANNING` | Scan in progress |
| `AVAILABLE` | Scan passed |
| `REJECTED_BY_SECURITY_SCAN` | Scan failed |

### Rules

- A document must NOT become permanently accessible until scanning succeeds
- Do NOT expose security failure details to untrusted users unnecessarily

---

## 32. Storage Security

### Requirements

- Storage must NOT be publicly served
- Use generated filenames (never user-provided)
- Use strict filesystem permissions
- Separate originals and reviewed artifacts logically
- Support backups
- Support retention policies
- Application service account should have **minimum required permissions**

---

## 33. Encryption

| Layer | Requirement |
|---|---|
| In transit | TLS |
| At rest | Encrypted disks/storage (where deployment supports it) |
| Secrets | Environment/secret management |

### Never Commit to Git

- Passwords
- API keys
- Encryption keys
- Database credentials
- Production secrets

---

## 34. Redis Usage

Use Redis for:

| Purpose | Example |
|---|---|
| Queues | Upload → Queue → Virus Scan → PDF Processing → Hash → Notify |
| Notifications | Real-time notification delivery |
| Rate limiting | Login, upload, API endpoints |
| Cache | Frequently accessed data |
| Temporary state | Review locks, session data |

> Don't make the HTTP request wait for expensive processing if you don't need to.

---

## 35. Audit Logging

### Auditable Events

**Authentication:**
- `LOGIN_SUCCESS`, `LOGIN_FAILED`, `LOGOUT`
- `PASSWORD_CHANGED`, `ADMIN_LOGIN`

**User Management:**
- `USER_CREATED`, `USER_DISABLED`

**Documents:**
- `DOCUMENT_CREATED`, `DOCUMENT_UPLOADED`, `DOCUMENT_VIEWED`
- `DOCUMENT_DOWNLOADED`, `DOCUMENT_SUBMITTED`

**Reviews:**
- `REVIEW_STARTED`, `ANNOTATION_SAVED` / `ANNOTATION_CREATED` / `ANNOTATION_UPDATED` / `ANNOTATION_DELETED`
- `REVIEW_SAVED`

**Versions:**
- `VERSION_CREATED`

**Notifications:**
- `NOTIFICATION_SENT` / `NOTIFICATION_CREATED`, `NOTIFICATION_READ`

### Audit Record Fields

| Field | Description |
|---|---|
| `user_id` | Who performed the action |
| `action` | What action was taken |
| `document_id` | Related document (if applicable) |
| `document_version_id` | Related version (if applicable) |
| `timestamp` | When it happened |
| `ip_address` | Client IP |
| `user_agent` | Client browser/app |
| `request_id` | Correlation ID |
| `metadata` | Additional context (JSON) |

### Rules

- Audit records must **NOT be editable** by normal users
- Don't allow ordinary users to edit or delete audit records
- For production, consider shipping audit logs to a **separate append-only/logging system** so compromising the application server doesn't allow rewriting the historical audit trail

---

## 36. Backups

### What to Back Up

- PostgreSQL database
- Original PDFs
- Reviewed PDFs
- Audit logs
- Configuration required for recovery

### Backup Strategy (3-2-1 Rule)

```text
3 copies
2 different storage media
1 off-site/offline copy
```

### Requirements

- Encrypted backups
- Multiple copies
- Off-site/offline backup
- Regular restore testing
- For sensitive government documents: immutable backup target

> **A backup that has never been restored/tested is NOT considered reliable.**

---

## 37. Logging and Monitoring

### Application Logs Must NOT Contain

- Passwords
- Authentication tokens
- Document contents
- Encryption keys
- Unnecessary sensitive information

### Requirements

- Log security events
- Use structured logging
- Include request/correlation IDs
- Production should use centralized logs and monitoring

---

## 38. Error Handling

### Never Expose to Normal Users

- Stack traces
- Database errors
- Storage paths
- Internal service details
- Environment variables

### Rules

- Development: detailed errors OK
- Production: **generic user-facing error messages only**

---

## 39. Testing Requirements

### Feature Tests

| Area | What to Test |
|---|---|
| Authentication | Login, logout, session management |
| Authorization | Policy enforcement for all roles |
| Department isolation | Users can only access own department |
| Category behavior | Dynamic categories work correctly |
| Document upload | Full upload pipeline |
| PDF validation | Magic bytes, MIME, parser checks |
| Draft creation | Save and edit drafts |
| Submission | Submit workflow |
| Review creation | Admin review flow |
| Annotation persistence | Annotations saved and loaded correctly |
| Reviewed PDF generation | Flattened PDF created correctly |
| Versioning | Multiple versions tracked correctly |
| Notifications | Created and delivered correctly |
| Audit logs | Events recorded correctly |
| Unauthorized access | Properly denied |
| Rate limiting | Limits enforced |

### Critical Security Tests

| Test | Expected Result |
|---|---|
| Uploader A accesses Department B documents | **DENIED** |
| Uploader modifies submitted version | **DENIED** |
| Uploader calls admin review endpoint | **DENIED** |
| User downloads unauthorized PDF | **DENIED** |
| User modifies another user's notification | **DENIED** |
| User changes document department via request manipulation | **DENIED** |
| User accesses inactive/unauthorized resources | **DENIED** |

---

## 40. Coding Standards

### Use

- Strict TypeScript
- Laravel conventions
- Form Requests for validation
- Policies for authorization
- Services for complex business logic
- Jobs for asynchronous processing
- Events/Listeners where useful
- Database transactions for critical workflows
- DTO/Value Objects where they improve clarity
- Meaningful names
- Small, focused components
- No duplicated business logic

### Avoid

- Giant controllers
- Business logic inside Vue components
- Authorization logic only in Vue
- Hard-coded departments/categories
- Direct public file URLs
- Database queries scattered throughout UI components
- Unnecessary abstraction
- Premature microservices

---

## 41. Development Phases

### Recommended Build Order

| Phase | Components |
|---|---|
| **Phase 1 — Foundation** | Laravel, PostgreSQL, Redis, Docker, Authentication, Users, Departments, Categories, RBAC |
| **Phase 2 — Documents** | Upload, Private storage, Validation, Quarantine, Document metadata, Document versions, Draft, Submit |
| **Phase 3 — Admin** | Inbox, Priority categories, Unread/read, Review queue, Tablet responsive layout |
| **Phase 4 — PDF Review** | PDF.js, Stylus input, Pen, Highlighter, Eraser, Undo, Redo, Annotation storage |
| **Phase 5 — Review Processing** | Save Review, Flatten annotations, Generate reviewed PDF, Version history, Notification |
| **Phase 6 — Security** | MFA, Rate limiting, Audit logs, Antivirus, Security headers, Storage isolation, PDF worker isolation, Encryption, Backup |
| **Phase 7 — Production** | Reverse proxy, TLS, Separate storage server, Monitoring, Centralized logs, Backup server, Disaster recovery, Security testing |

> After each phase, run tests and verify the system still works.

### First Vertical Slice (Demo Priority)

```text
Login → Department → Upload PDF → Save Draft → Submit →
Admin Tablet Inbox → Open PDF → Handwrite with stylus →
Save Review → Generate reviewed PDF → Notify uploader →
Uploader opens reviewed PDF → Re-upload new version
```

Once this works end-to-end, everything else can be layered on.

---

## 42. Seed Data

### Categories

| Name |
|---|
| Urgent |
| Medium |
| Normal |

### Departments

| Name |
|---|
| Finance |
| Human Resources |
| Information Technology |
| Administration |
| Planning |

### Users

| Name | Role |
|---|---|
| Administrator | Admin / Reviewer |
| Finance User | Department Uploader |
| HR User | Department Uploader |
| IT User | Department Uploader |
| Administration User | Department Uploader |
| Planning User | Department Uploader |

### Additional Seed Data

- Documents in different states (DRAFT, SUBMITTED, UNDER_REVIEW, REVIEWED)
- Several document versions
- Notifications
- Audit history

---

## 43. Demo Scenario

The demo must support this **complete end-to-end scenario**:

| Step | Action |
|---|---|
| 1 | Login as Finance user |
| 2 | Create a PDF document |
| 3 | Select "Urgent" category |
| 4 | Save Draft |
| 5 | Submit |
| 6 | Logout |
| 7 | Login as Administrator |
| 8 | See document in Inbox |
| 9 | Open document |
| 10 | PDF opens in tablet-optimized viewer |
| 11 | Administrator writes directly on PDF using pen |
| 12 | Administrator highlights a section |
| 13 | Administrator saves the review |
| 14 | System generates reviewed PDF |
| 15 | System marks document `REVIEWED` |
| 16 | System creates notification |
| 17 | Logout |
| 18 | Login as Finance user |
| 19 | Notification is highlighted as unread |
| 20 | Open notification |
| 21 | Open reviewed PDF |
| 22 | See administrator handwriting embedded in PDF |
| 23 | Upload revised version |
| 24 | Submit again |
| 25 | Administrator sees new version in Inbox |
| 26 | Review again |
| 27 | Save review |
| 28 | Notification is generated again |
| 29 | Document history contains every version/review |

> **There must NEVER be an Approve or Reject action in this workflow.**

---

## 44. Definition of Done

A feature is **not complete** merely because it works visually. For every feature verify:

| # | Check |
|---|---|
| 1 | UI works |
| 2 | Backend works |
| 3 | Authorization works |
| 4 | Validation works |
| 5 | Error handling works |
| 6 | Audit logging is implemented (where appropriate) |
| 7 | Tests exist |
| 8 | Responsive behavior works |
| 9 | Tablet behavior works |
| 10 | Accessibility is reasonable |
| 11 | No sensitive data is leaked |
| 12 | No original PDF is overwritten |

---

## References

- [Laravel 13.x — Authentication](https://laravel.com/docs/12.x/authentication)
- [Laravel 13.x — Authorization (Policies)](https://laravel.com/docs/12.x/authorization)
- [OWASP — File Upload Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/File_Upload_Cheat_Sheet.html)
- [PostgreSQL — Row Security Policies](https://www.postgresql.org/docs/current/ddl-rowsecurity.html)


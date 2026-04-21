# Project Plan

Use this document to outline milestones, risks, and weekly goals.

## Team
- **Naman Singhal (2024114013)**
- **Samyak Jain (2024101062)**
- **Samarth Singla (2024101020)**
- **Shreyash Lohare (2024111026)**
- **Ipsit Subuddhi (2024101003)**

## Milestones

- **Week 1 (Jan 25 - Jan 31): Project Setup & Ideation**
  - Initial repository configuration and GitHub Classroom setup.
  - Drafted and uploaded the initial Project Synopsis.

- **Week 2 (Feb 1 - Feb 7): Management & Tracking Initialization**
  - Uploaded Status Trackers.
  - Conducted initial meetings and uploaded Minutes of Meetings (MOMs).

- **Week 3 (Feb 8 - Feb 14): Core Planning**
  - Prepared and formalized the initial Project Plan.

- **Week 4 (Feb 15 - Feb 21): Requirement Formalization**
  - Drafted and uploaded Software Requirements Specification (SRS) Version 1.

- **Week 5 (Feb 22 - Feb 28): Basic Infrastructure**
  - Simplified and updated localized setup instructions in README workspace.
  - Formalized directory structure and Flutter app scaffold.

- **Week 6 (Mar 1 - Mar 7): Portal Development Blitz & R1 Preparation**
  - Built FPCL Admin portal, SME dashboard, and Supplier portal.
  - Implemented farmer registration, advisory alerts, and RAE management.
  - Completed real-time chat implementation.
  - Prepared offline sync components and profile screens.

- **Week 7 (Mar 8 - Mar 14): Workflow Refinement & Submissions**
  - Implemented the multi-stage order approval workflow and refund tracking.
  - Integrated multi-crop support in farmer forms and interactive charts on the admin panel.
  - Prepped and tracked "Bugs.md" for QA testing.
  - Executed Release 1 (R1) presentation and merged critical UI fixes.

- **Week 8 (Mar 15 - Mar 21): QA & Bug Fixing**
  - Monitored and closed initial R1 feedback bugs.
  - Client communications tracked via MOM6.

- **Week 9 (Mar 22 - Mar 28): Authorization & Delivery Infrastructure**
  - Enhanced authorization rules and push notifications system.
  - Structured Delivery Partner dashboard initial skeleton.

- **Week 10 (Mar 29 - Apr 4): Geolocation integration**
  - Implemented Google Maps tracking for delivery partners.
  - Validated product return & dispatch delivery flows.

- **Week 11 (Apr 5 - Apr 11): Localization & Test Driven Development**
  - Added robust localization (Telugu & English) with a custom LanguagePicker logic.
  - Enhanced RAE onboarding to include village/mandal assignments.
  - Authored rigorous unit and widget tests for SME, RAE, and Admin functionalities.

- **Week 12 (Apr 12 - Apr 18): Full E2E Integration & Design Formalization**
  - Developed pure-Dart E2E full integration tests covering the 6-stage core order workflow.
  - Uploaded final formalized Product Design document.
  - Polished offline shopping cart workflows and fixed routing bugs across Android modules.

- **Week 13 (Apr 19 - Apr 25): App Distribution & Final Polish**
  - Transformed RAE onboarding into a dual SMS/Email notification pipeline with Nodemailer.
  - Implemented embedded Android APK download links via Google Drive on Cloud Functions.
  - Completed locked-chat enforcement to block post-resolution messaging.
  - Updated the final TestPlan.xlsx reflecting push notifications and boundary case validation.

## Risks & Mitigations

- **Risk:** Dropped internet connections in rural areas causing data loss for orders/advisories.
  - **Mitigation:** Implemented robust Offline Sync capability with SQLite caching to stage outbound API writes until connectivity is restored.

- **Risk:** High barrier to entry for end users due to language constraints.
  - **Mitigation:** Built multi-language support (English and Telugu) with a persistent locale-saving mechanism so the interface is accessible to rural workers.

- **Risk:** Fragmented workflows across 5 distinct portals leading to broken system state transitions.
  - **Mitigation:** Enforced a strict 6-stage formalized approval state machine (Pending -> SME -> Admin -> Supplier -> Dispatch -> Delivered) validated with extensive full-scale E2E automated tests.

- **Risk:** APK distribution complexity for unlisted mobile instances.
  - **Mitigation:** Automated an SMTP-based mailing workflow to blast the latest APK download links directly to newly onboarded RAEs.

## Notes
- All major project requirements and workflows are covered as per the SRS and Product Design specifications.
- Regular updates and progress were thoroughly maintained through Status Trackers and Moments of Meeting (MOMs).

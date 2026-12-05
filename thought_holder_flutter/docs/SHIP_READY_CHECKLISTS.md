# Ship-ready checklists and the in-app questions

The owner keeps a full set of ship-ready checklists (universal, website, app, embedded, robotics, data/AI, OWASP security,
AI-assisted work, ship-day ritual). The app turns the most useful items into tap-to-add steps so a person does not need the
document open. Work order: **Design, Content, Build, Security, Test, Ship, Review.** Rule: **AI writes, I verify.**

| Checklist part | In-app topic (`lib/services/smart_questions.dart`) | Trigger words (examples) |
|---|---|---|
| A, B, C, G, H, I (software, web, app, security, AI review, ship day) | `software`: stage, attacker hat, ship day | website, app, api, bug, deploy, flutter, github, ship |
| D (embedded and hardware) | `hardware`: power, firmware, before install | esp32, arduino, sensor, servo, firmware, lora, solder |
| E (robotics) | `robotics`: safety first, sensing and testing | robot, drone, rover, yolo, e-stop |
| F (data, AI, notebooks) | `data` | dataset, notebook, churn, model, dashboard |
| Everyday | `pack`, `cook`, `wash`, `buy` (+ "before you pay"), `home`, `health`, `plan`, `admin`, `contact`, `write`, `study`, `make` | pack, cook, laundry, buy, tidy, gym |

## Adding or changing a topic
1. Add a `_Topic(id, RegExp, SmartQuestion, [follow-ups])` in `smart_questions.dart`. Each option is a short label plus the step it becomes.
2. When two topics match equally, the later (more specific) one wins, so keep general topics near the top of the list.
3. Add a case to `test/smart_topics_more_test.dart`.
4. Update this table.

The full checklist text lives with the owner (A3PK Labs). Do not paste secrets or private data into it.

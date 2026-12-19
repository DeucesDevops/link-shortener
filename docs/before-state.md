# Before: the hand-built setup (week 4)

Fill this in as if you were writing it for a client.

| Area | What's there now | Risk | Fixed in |
| --- | --- | --- | --- |
| Hosting | One EC2 server, app and PostgreSQL on the same box | One failure takes everything down | Week 6 |
| Backups | None | A disk failure loses every link | Week 6 (RDS backups) |
| Deploys | SSH in, copy files, restart | Slow, error-prone, no history | Week 5 |
| Access | SSH open to the internet | Brute-force and exposure | Week 6 |
| Infrastructure | Clicked in the console | Nobody can rebuild it or see changes | Week 4 |
| Secrets | Database password in a file on the server | Leaks with the server | Week 6 (Secrets Manager) |
| Monitoring | None | Outages found by users | Week 8 |

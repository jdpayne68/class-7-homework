# Phase 1: Armageddon Labs

Each lab is cumulative and independently runnable:

- `lab12/`: protected API, WAF logging, analyzer, and threat correlation
- `lab12a/`: Lab 12 plus EventBridge routing, SOAR incident handling, and SNS
- `lab12b/`: Lab 12a plus an executive dashboard Lambda and S3 reports

Resource names include each lab's default `project_name`, allowing the labs to be
deployed separately. Destroy one lab before reusing an identical custom project name.

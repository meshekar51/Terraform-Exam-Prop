# module: bucket-pair

Creates one bucket in a primary region and one in a secondary region, plus the replication
configuration between them.

**This module must accept TWO aws provider configurations.** It must not declare any
`provider` block of its own — only a `configuration_aliases` entry.

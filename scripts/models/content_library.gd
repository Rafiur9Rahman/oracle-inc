class_name ContentLibrary
extends Resource
## A flat list of content definitions of one kind (outcomes, clients, ...).
## Authored as a single .tres per category with inline sub-resources. ContentDB
## indexes `entries` by each entry's `id`. Adding content = adding an entry here;
## no code change.

@export var entries: Array[Resource] = []

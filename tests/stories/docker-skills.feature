Feature: Docker work is done with Docker's own skills
  Docker publishes skills for coding agents (github.com/docker/skills, the Claude Code plugin
  "docker-skills"): how to write a Dockerfile, how to put a project into Docker, how to wire
  services with Compose, and what to say and ask before a command that deletes. A project made
  by the kit tests in Docker, yet its agents write and review Docker files from memory, not one
  of them can load a skill, and nothing stands between an agent and "docker system prune".
  Now a new project asks for Docker's skills, says which of them goes with which Docker work,
  lets the three agents that plan, change and review Docker files load them, and asks the owner
  before any of 18 Docker commands that delete. And the kit's own Docker files are read against
  the skills: each finding fixed, or kept with its reason beside it.
  The plugin brings 11 skills and a project uses 4 of them; the other 7 are for Docker
  Sandboxes and Docker Agent, which the kit does not use.

  # ---------- 1. A new project asks for Docker's skills (both types) ----------
  Scenario: The project names the skills it needs
    Given a project of either type made by the kit
    Then its settings name Docker's marketplace, the GitHub repository "docker/skills", and turn on the plugin "docker-skills@docker"
    And nothing of the skills is copied into the project: they stay Docker's and follow Docker's releases

  Scenario: The project says how to get them, once per machine
    Given a project of either type made by the kit
    Then the steps printed after init and CLAUDE.md give the two commands: "claude plugin marketplace add docker/skills" and "claude plugin install docker-skills@docker"
    And they say an owner who has turned the plugin on in claude.ai already has it, in cloud sessions and in the terminal, and needs neither command
    And installing stays the owner's step: the settings do not let Claude run either command without asking

  Scenario: A session without the skills says so
    Given a session that lists no "docker-skills" skill
    When it is given Docker work that a skill covers
    Then CLAUDE.md has it tell the owner the skills are missing, with the two commands, and go on with care
    And it never says a skill was used when it was not

  # ---------- 2. Which skill for which work (both types) ----------
  Scenario: CLAUDE.md says which skill goes with which Docker work
    Given a project of either type made by the kit
    Then CLAUDE.md, where it says how the tests run in Docker, names the skill to load before each kind of Docker work:
      | Docker work                                                                         | skill                         |
      | changing the test image (a Dockerfile, .dockerignore) or how docker-test.sh runs it | docker-build-strategies       |
      | putting something new into Docker: a first Dockerfile, a database, another service  | docker-project-foundations    |
      | writing or changing a compose.yaml                                                  | docker-compose-patterns       |
      | any Docker command that deletes, kills or resets                                    | docker-destructive-guardrails |
    And it says the skill is loaded before the work, not after
    And a plain test run ("./docker-test.sh") needs no skill

  # ---------- 3. The agents can reach the skills (both types) ----------
  Scenario: The agents that plan, change and review Docker files can load a skill
    Given a project of either type made by the kit
    Then "planner", "implementer" and "reviewer" have the Skill tool, and each one's file says when to load which of Docker's skills
    And a headless swarm worker, which does an implementer's job, may load a skill too
    And the other agents are as they were: none of them changes a Docker file

  Scenario: The reviewer holds a Docker change to the skill
    Given a diff that changes a Dockerfile, .dockerignore, a compose.yaml or docker-test.sh
    Then the reviewer's file has it load the skill for that file and read the diff against it
    And it rejects what breaks one of the skill's rules, unless a comment beside it says why

  Scenario: The test-runner never cleans Docker up to make a run start
    Given a run that cannot start because Docker is full, stuck or missing
    Then the test-runner's file has it report that in one line and remove nothing

  # ---------- 4. Docker commands that delete ask first (both types) ----------
  Scenario: A Docker command that deletes asks the owner first
    Given a project of either type made by the kit
    When Claude or an agent runs any of these:
      | docker system prune  | docker container prune | docker image prune  | docker volume prune |
      | docker network prune | docker builder prune   | docker buildx prune | docker rm           |
      | docker rmi           | docker image rm        | docker container rm | docker volume rm    |
      | docker network rm    | docker kill            | docker buildx rm    | docker context rm   |
      | docker compose down  | docker compose rm      |                     |                     |
    Then Claude Code asks the owner before the command runs, in every permission mode
    And CLAUDE.md has Claude say first exactly what will be lost, as Docker's guardrails skill asks

  Scenario: The tests still run without a question
    Given a project of either type made by the kit
    Then "./docker-test.sh" runs without asking, as before, and removes only its own container when the run ends
    And a headless swarm worker cannot run "docker" at all, as before

  # ---------- 5. The kit's own Docker files, read against the skills ----------
  Scenario: The js test image follows the build skill
    Given a js project made by the kit
    Then .devcontainer/Dockerfile starts with "# syntax=docker/dockerfile:1" and names both of its stages
    And npm reads package.json and package-lock.json from a mount, so neither is copied into a layer
    And what npm and apt download goes to cache mounts, so no layer has to clean up after them
    And the base images stay pinned to a version, and .dockerignore still lets in only the two npm manifests

  Scenario: What differs from the skill says why, in the file
    Given a project of either type made by the kit
    Then the js Dockerfile sets no user of its own, and a comment says why: docker-test.sh always runs the container as the owner's own user, so what it writes into the worktree is theirs
    And the Java docker-test.sh keeps "--network=host" and "--ipc=host", with the reasons already written there
    And any other finding of the read is fixed, with a check in test-kit.sh, or listed for the owner with the reason it stays

  Scenario: The changed image still passes
    When the owner runs "./test-kit.sh --full"
    Then a new js project builds its image from the changed Dockerfile and its full Docker run exits 0
    And a new Java project's full Docker run exits 0 too

  # ---------- 6. The kit itself ----------
  Scenario: Work on the kit's Docker files uses the skills too
    Given the kit's own CLAUDE.md
    Then it says a Docker file under template/ is changed with "docker-build-strategies" loaded, and proved with "./test-kit.sh --full"
    And the add-project-type skill has a new type's Docker files written with "docker-project-foundations" and "docker-build-strategies"

  Scenario: The live check shows a real agent loading a Docker skill
    When the owner runs "./test-kit.sh --live" on a machine that has the plugin
    Then in the real session the implementer loads "docker-build-strategies" with its Skill tool
    And on a machine without the plugin the check says it was skipped, and why, and the rest of the live check is as before

  Scenario: The design document and the README say it
    Then docs/design.md and README.md say what Docker's skills are, how a project gets them, which agents load them and which commands ask first

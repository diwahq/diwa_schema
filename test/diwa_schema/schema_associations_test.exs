defmodule DiwaSchema.SchemaAssociationsTest do
  use ExUnit.Case, async: true

  alias DiwaSchema.Enterprise.{ApiKey, Organization, Secret, UsageRecord}
  alias DiwaSchema.Team.{HitlEscalation, IngestJob, Plan, Session, ShortcutAlias, Task}

  @all_schemas [
    ApiKey,
    Organization,
    Secret,
    UsageRecord,
    HitlEscalation,
    IngestJob,
    Plan,
    Session,
    ShortcutAlias,
    Task
  ]

  @context_id_schemas [
    UsageRecord,
    Session,
    Plan,
    Task,
    IngestJob,
    HitlEscalation
  ]

  describe "all diwa_schema schemas" do
    test "no association references a missing module" do
      for schema <- @all_schemas,
          assoc_name <- schema.__schema__(:associations) do
        assoc = schema.__schema__(:association, assoc_name)

        assert Code.ensure_loaded?(assoc.related),
               "#{inspect(schema)} association :#{assoc_name} points to missing module #{inspect(assoc.related)}"

        assert function_exported?(assoc.related, :__schema__, 1),
               "#{inspect(schema)} association :#{assoc_name} target #{inspect(assoc.related)} is not an Ecto.Schema"
      end
    end
  end

  describe "Organization" do
    test "has no broken :contexts association and surfaces changes cleanly for insert" do
      assert Organization.__schema__(:associations) == []

      changeset = Organization.changeset(%Organization{}, %{name: "Acme", slug: "acme-123"})
      assert changeset.valid?

      {keep_fields, _drop_fields} = Organization.__schema__(:insertable_fields)
      assocs = Organization.__schema__(:associations)

      surfaced =
        Ecto.Changeset.Relation.surface_changes(changeset, %Organization{}, keep_fields ++ assocs)

      assert surfaced.valid?
    end
  end

  describe "schemas with plain context_id field" do
    test "have no :context association and retain :context_id as :binary_id" do
      for schema <- @context_id_schemas do
        assert schema.__schema__(:associations) == [],
               "Expected #{inspect(schema)} to have no associations, got: #{inspect(schema.__schema__(:associations))}"

        assert :context_id in schema.__schema__(:fields),
               "Expected #{inspect(schema)} to retain :context_id field"

        assert schema.__schema__(:type, :context_id) == :binary_id,
               "Expected #{inspect(schema)} :context_id to be :binary_id"
      end
    end

    test "HitlEscalation retains :memory_a_id and :memory_b_id as :binary_id" do
      assert :memory_a_id in HitlEscalation.__schema__(:fields)
      assert :memory_b_id in HitlEscalation.__schema__(:fields)
      assert HitlEscalation.__schema__(:type, :memory_a_id) == :binary_id
      assert HitlEscalation.__schema__(:type, :memory_b_id) == :binary_id
    end

    test "changesets cast and validate context_id and memory IDs" do
      ctx_id = Ecto.UUID.generate()
      org_id = Ecto.UUID.generate()
      conflict_id = Ecto.UUID.generate()
      mem_a_id = Ecto.UUID.generate()
      mem_b_id = Ecto.UUID.generate()

      usage_cs =
        UsageRecord.changeset(%UsageRecord{}, %{
          context_id: ctx_id,
          provider: "openai",
          model: "gpt-4o",
          operation: "complete"
        })

      assert usage_cs.valid?
      assert Ecto.Changeset.get_field(usage_cs, :context_id) == ctx_id

      session_cs =
        Session.changeset(%Session{}, %{
          context_id: ctx_id,
          actor: "builder",
          started_at: DateTime.utc_now()
        })

      assert session_cs.valid?
      assert Ecto.Changeset.get_field(session_cs, :context_id) == ctx_id

      plan_cs = Plan.changeset(%Plan{}, %{context_id: ctx_id, status: "Planning"})
      assert plan_cs.valid?
      assert Ecto.Changeset.get_field(plan_cs, :context_id) == ctx_id

      task_cs = Task.changeset(%Task{}, %{context_id: ctx_id, title: "Fix schema"})
      assert task_cs.valid?
      assert Ecto.Changeset.get_field(task_cs, :context_id) == ctx_id

      ingest_cs =
        IngestJob.changeset(%IngestJob{}, %{
          context_id: ctx_id,
          status: "pending",
          source_type: "git"
        })

      assert ingest_cs.valid?
      assert Ecto.Changeset.get_field(ingest_cs, :context_id) == ctx_id

      hitl_cs =
        HitlEscalation.changeset(%HitlEscalation{}, %{
          conflict_id: conflict_id,
          context_id: ctx_id,
          organization_id: org_id,
          memory_a_id: mem_a_id,
          memory_b_id: mem_b_id
        })

      assert hitl_cs.valid?
      assert Ecto.Changeset.get_field(hitl_cs, :context_id) == ctx_id
      assert Ecto.Changeset.get_field(hitl_cs, :memory_a_id) == mem_a_id
      assert Ecto.Changeset.get_field(hitl_cs, :memory_b_id) == mem_b_id
    end
  end
end

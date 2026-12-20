import type { PGlite } from "@electric-sql/pglite";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import {
  CLAIM_METHODS,
  CLAIM_STATUSES,
  DEAL_TYPES,
  LISTING_STATUSES,
  MEDIA_TYPES,
  PLAN_TIERS,
  PROPERTY_TYPES,
  REPORT_REASONS,
  USER_ROLES,
} from "@/lib/listing/constants";
import { toSearchRpcArgs, DEFAULT_SEARCH_FILTERS } from "@/lib/search/filters";
import { slugify } from "@/lib/slug";
import { createTestDatabase, readSql } from "./harness";

let db: PGlite;

beforeAll(async () => {
  db = await createTestDatabase({ seed: true });
});

afterAll(async () => {
  await db?.close();
});

async function rows<T = Record<string, unknown>>(sql: string, params: unknown[] = []): Promise<T[]> {
  return (await db.query<T>(sql, params)).rows;
}

type Card = {
  title: string;
  rent_fcfa: number;
  status: string;
  neighbourhood_slug: string;
  cover_thumb_path: string | null;
  lng: number | null;
  lat: number | null;
  total_count: number;
};

function search(filters: object = {}, options: { bbox?: number[]; sort?: string; page?: number; pageSize?: number } = {}) {
  return rows<Card>(
    `select title, rent_fcfa, status, neighbourhood_slug, cover_thumb_path, lng, lat, total_count::int
     from public.search_listings($1::jsonb, $2::double precision[], $3, $4, $5)`,
    [JSON.stringify(filters), options.bbox ?? null, options.sort ?? "newest", options.page ?? 1, options.pageSize ?? 60],
  );
}

describe("schema", () => {
  it("keeps the TypeScript vocabularies in sync with the Postgres enums", async () => {
    const enums: Record<string, readonly string[]> = {
      user_role: USER_ROLES,
      deal_type: DEAL_TYPES,
      property_type: PROPERTY_TYPES,
      listing_status: LISTING_STATUSES,
      plan_tier: PLAN_TIERS,
      media_type: MEDIA_TYPES,
      report_reason: REPORT_REASONS,
      claim_status: CLAIM_STATUSES,
      claim_method: CLAIM_METHODS,
    };

    for (const [name, expected] of Object.entries(enums)) {
      const [{ labels }] = await rows<{ labels: string[] }>(
        `select array_agg(e.enumlabel::text order by e.enumsortorder) as labels
         from pg_enum e
         join pg_type t on t.oid = e.enumtypid
         join pg_namespace n on n.oid = t.typnamespace
         where n.nspname = 'public' and t.typname = $1`,
        [name],
      );
      expect(labels, name).toEqual([...expected]);
    }
  });

  it("enables row level security on every public table", async () => {
    const unprotected = await rows(
      `select c.relname
       from pg_class c
       join pg_namespace n on n.oid = c.relnamespace
       where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity`,
    );
    expect(unprotected).toEqual([]);
  });

  it("lets anonymous visitors read only the public tables, and write nothing", async () => {
    const grants = await rows<{ table_name: string; privilege_type: string }>(
      `select distinct table_name, privilege_type
       from information_schema.role_table_grants
       where table_schema = 'public' and grantee = 'anon'
       order by 1, 2`,
    );
    expect(grants).toEqual([
      { table_name: "agencies", privilege_type: "SELECT" },
      { table_name: "app_settings", privilege_type: "SELECT" },
      { table_name: "cities", privilege_type: "SELECT" },
      { table_name: "listing_media", privilege_type: "SELECT" },
      { table_name: "listings", privilege_type: "SELECT" },
      { table_name: "neighbourhoods", privilege_type: "SELECT" },
    ]);

    const columnGrants = await rows(
      `select 1 from information_schema.role_column_grants
       where table_schema = 'public' and grantee = 'anon' and privilege_type <> 'SELECT'`,
    );
    expect(columnGrants).toEqual([]);
  });

  it("exposes only the intended functions to anonymous visitors", async () => {
    const callable = await rows<{ name: string }>(
      `select p.proname::text as name
       from pg_proc p
       join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')
       order by 1`,
    );
    expect(callable.map((row) => row.name)).toEqual([
      "can_manage_listing",
      "current_user_role",
      "is_active_user",
      "is_admin",
      "is_agency_member",
      "is_agency_owner",
      "jsonb_int",
      "jsonb_int_array",
      "jsonb_text_array",
      "search_listings",
      "search_neighbourhoods",
      "search_normalize",
      "slugify",
    ]);
  });

  it("creates the four storage buckets, with originals and imports private", async () => {
    const buckets = await rows(`select id, public from storage.buckets order by id`);
    expect(buckets).toEqual([
      { id: "agency-logos", public: true },
      { id: "imports", public: false },
      { id: "listing-media", public: true },
      { id: "listing-originals", public: false },
    ]);
  });
});

describe("reference data", () => {
  it("has Lomé as the only active city", async () => {
    const cities = await rows(`select slug, is_active from public.cities order by is_active desc, slug`);
    expect(cities).toEqual([
      { slug: "lome", is_active: true },
      { slug: "atakpame", is_active: false },
      { slug: "kara", is_active: false },
      { slug: "kpalime", is_active: false },
      { slug: "sokode", is_active: false },
    ]);
  });

  it("has the 47 Lomé quarters, slugged the same way in SQL and TypeScript", async () => {
    const quarters = await rows<{ name: string; slug: string }>(
      `select n.name, n.slug from public.neighbourhoods n
       join public.cities c on c.id = n.city_id where c.slug = 'lome'`,
    );
    expect(quarters).toHaveLength(47);
    for (const quarter of quarters) {
      expect(slugify(quarter.name), quarter.name).toBe(quarter.slug);
    }
  });

  it("finds quarters without accents and with typos", async () => {
    const find = async (query: string) =>
      (await rows<{ name: string }>(`select name from public.search_neighbourhoods($1)`, [query])).map(
        (row) => row.name,
      );

    expect((await find("hedzra"))[0]).toBe("Hédzranawoé");
    expect((await find("HÉDZRANAWOE"))[0]).toBe("Hédzranawoé");
    expect((await find("tokoin wuti"))[0]).toBe("Tokoin Wuiti");
    expect(await find("be")).toEqual(["Bè", "Bè Kpota", "Ségbé"]);
    expect(await find("   ")).toEqual([]);
  });
});

describe("seed data", () => {
  it("loads about 30 fake listings across statuses", async () => {
    const byStatus = await rows<{ status: string; n: number }>(
      `select status::text, count(*)::int as n from public.listings group by status`,
    );
    const counts = Object.fromEntries(byStatus.map((row) => [row.status, row.n]));
    expect(counts).toEqual({ live: 24, rented: 1, pending_review: 2, draft: 1, rejected: 1, archived: 1 });
  });

  it("creates the demo accounts with verified, clearly fake phone numbers", async () => {
    const profiles = await rows(`select role::text, phone from public.profiles order by phone`);
    expect(profiles).toEqual([
      { role: "admin", phone: "22800000001" },
      { role: "owner", phone: "22800000002" },
      { role: "owner", phone: "22800000003" },
      { role: "renter", phone: "22800000004" },
    ]);
  });

  it("gives every listing a private row with a WhatsApp number", async () => {
    const missing = await rows(
      `select l.id from public.listings l
       left join public.listing_private lp on lp.listing_id = l.id
       where lp.contact_whatsapp is null`,
    );
    expect(missing).toEqual([]);
  });

  it("never stores the real pin as the public point", async () => {
    const [{ pinned, min, max }] = await rows<{ pinned: number; min: number; max: number }>(
      `select count(*)::int as pinned,
              min(extensions.st_distance(l.public_point, lp.exact_point)) as min,
              max(extensions.st_distance(l.public_point, lp.exact_point)) as max
       from public.listings l
       join public.listing_private lp on lp.listing_id = l.id
       where lp.exact_point is not null`,
    );
    expect(pinned).toBe(25);
    expect(min).toBeGreaterThanOrEqual(49.5);
    expect(max).toBeLessThanOrEqual(150.5);
  });
});

describe("search_listings", () => {
  it("returns public listings with photos by default, newest first", async () => {
    const cards = await search();
    // 24 live + 1 recently rented, minus 1 live listing without photo.
    expect(cards).toHaveLength(24);
    expect(cards[0].total_count).toBe(24);
    expect(cards[0].title).toBe("Villa 4 chambres avec jardin à Agoè");
    expect(cards.every((card) => card.cover_thumb_path?.startsWith("seed/"))).toBe(true);
    expect(cards.filter((card) => card.status === "rented")).toHaveLength(1);
  });

  it("includes listings without photo when asked", async () => {
    expect(await search({ with_photos: false })).toHaveLength(25);
  });

  it("accepts the arguments built by toSearchRpcArgs()", async () => {
    const args = toSearchRpcArgs({ ...DEFAULT_SEARCH_FILTERS, neighbourhoods: ["baguida"], maxRent: 200000 }, "lome");
    const cards = await search(args.filters, { sort: args.sort, page: args.page });
    expect(cards.map((card) => card.title)).toEqual(["Maison 3 chambres salon à Baguida"]);
  });

  it("filters by price, type, bedrooms, furnished, amenities and advance", async () => {
    const all = { with_photos: false };

    const cheap = await search({ ...all, max_rent: 20000 });
    expect(cheap.map((card) => card.rent_fcfa).sort()).toEqual([15000, 18000, 20000]);

    const midRange = await search({ ...all, min_rent: 100000, max_rent: 250000 });
    expect(midRange.every((card) => card.rent_fcfa >= 100000 && card.rent_fcfa <= 250000)).toBe(true);
    expect(midRange.length).toBeGreaterThan(0);

    expect((await search({ ...all, property_types: ["boutique", "bureau"] })).length).toBe(4);
    // "4" means four bedrooms or more.
    expect((await search({ ...all, bedrooms: [4] })).map((card) => card.title).sort()).toEqual([
      "Maison 4 chambres à Zanguéra",
      "Villa 4 chambres avec jardin à Agoè",
      "Villa duplex 5 chambres à Lomé 2",
      "Villa meublée avec piscine à Avépozo",
    ]);
    expect((await search({ ...all, furnished: true })).length).toBe(4);
    expect((await search({ ...all, amenities: ["gardiennage", "groupe_electrogene"] })).length).toBe(4);
    expect((await search({ ...all, max_advance_months: 3 })).length).toBe(5);
  });

  it("sorts by price", async () => {
    const ascending = await search({}, { sort: "price_asc" });
    const prices = ascending.map((card) => card.rent_fcfa);
    expect(prices).toEqual([...prices].sort((a, b) => a - b));

    const descending = await search({}, { sort: "price_desc" });
    expect(descending[0].rent_fcfa).toBe(800000);
  });

  it("paginates and reports the total", async () => {
    const first = await search({}, { pageSize: 10, page: 1 });
    const third = await search({}, { pageSize: 10, page: 3 });
    expect(first).toHaveLength(10);
    expect(third).toHaveLength(4);
    expect(third[0].total_count).toBe(24);
  });

  it("keeps listings without a pin in the list but off the map", async () => {
    const list = await search({ neighbourhoods: ["agoe-nyive"] });
    expect(list).toHaveLength(1);
    expect(list[0].lat).toBeNull();

    // A box around Lomé: only pinned listings match.
    const onMap = await search({}, { bbox: [1.0, 6.0, 1.5, 6.4] });
    expect(onMap).toHaveLength(22);
    expect(onMap.every((card) => card.lat !== null && card.lng !== null)).toBe(true);
  });

  it("floats featured listings to the top", async () => {
    await db.query(
      `update public.listings set featured_until = current_date + 7 where title = 'Chambre simple à Tokoin Wuiti'`,
    );
    const cards = await search();
    expect(cards[0].title).toBe("Chambre simple à Tokoin Wuiti");
    await db.query(`update public.listings set featured_until = null`);
  });

  it("hides rented listings once the visibility period is over", async () => {
    await db.query(`update public.app_settings set rented_visible_days = 1`);
    const cards = await search();
    expect(cards.filter((card) => card.status === "rented")).toHaveLength(0);
    await db.query(`update public.app_settings set rented_visible_days = 7`);
  });

  it("treats malformed filters as no filter instead of failing", async () => {
    const cards = await search({ min_rent: "abc", bedrooms: "two", property_types: "villa", furnished: "maybe" });
    expect(cards).toHaveLength(24);
  });
});

describe("row level security", () => {
  it("passes every check in supabase/tests/rls.sql", async () => {
    const passed: string[] = [];
    await db.exec(readSql("supabase/tests/rls.sql"), {
      onNotice: (notice) => {
        if (notice.message?.startsWith("ok - ")) passed.push(notice.message);
      },
    });
    expect(passed.length).toBeGreaterThanOrEqual(100);
  });
});

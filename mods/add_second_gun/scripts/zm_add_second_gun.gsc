// Two Primaries
// The Melee slot of a Zombies loadout may hold any gun (the menu part is
// lua\zm_add_second_gun_post.lua). Here: keep the match from replacing such a gun,
// then, when the class is built, move it to the secondary slot (which Zombies
// leaves empty) and put the standard knife on the melee button.
//
// Kronos-compiled scripts lose values kept in local variables, so everything
// lives on self.asg_*. Diagnostics: kronos\add_second_gun\state.json.

#using script_734dce84c468439b; // weapon:: (melee slot)
#using scripts\common\callbacks;
#using scripts\common\utility;
#using scripts\common\weapon;

#namespace zm_add_second_gun;

function private autoexec init()
{
    // the game's own switch for the check that only allows melee weapons there
    setdvar( @"scr_validate_tertiary", 0 );
    level callback::add( #"player_spawned", &on_spawned );
    level.asg_before = level.modeupdateloadoutclass;
    level.modeupdateloadoutclass = &on_class;
}

// Runs once a class is built, before any of its weapons is given.
function private on_class( struct )
{
    if ( !isdefined( level.asg_calls ) )
    {
        level.asg_calls = 0;
    }

    level.asg_calls++;

    if ( isdefined( level.asg_before ) )
    {
        self [[ level.asg_before ]]( struct );
    }

    if ( !isplayer( self ) || isbot( self ) || !utility::iszm() || !isdefined( struct ) )
    {
        return;
    }

    if ( !is_gun( struct.loadouttertiary ) || ( isdefined( struct.loadoutsecondary ) && struct.loadoutsecondary != "none" ) || !isdefined( struct.var_9dcef9a8722c3abb ) )
    {
        return;
    }

    self.asg_moved = struct.loadouttertiary;
    struct.loadoutsecondary = struct.loadouttertiary;
    struct.loadoutsecondaryattachments = struct.var_c6ea1bb7cfd9e16e;
    struct.loadoutsecondaryattachmentids = struct.var_d957b896dcfa75ed;
    struct.loadoutsecondarycamo = struct.loadouttertiarycamo;
    struct.loadoutsecondaryreticle = struct.loadouttertiaryreticle;
    struct.loadoutsecondarylootitemid = struct.var_ed9b3d4420e4e620;
    struct.loadoutsecondaryvariantid = struct.loadouttertiaryvariantid;
    struct.loadoutsecondarycosmeticattachment = struct.var_c3c185cb12ccad46;
    struct.loadoutsecondarystickers = struct.var_6f4ac9993a146618;
    struct.var_2bab3f4f3d38584a = struct.var_de6bc6d1e7c111ea;
    struct.var_8d1ed34c7709f241 = struct.var_ea6fecf8edebaf61;
    struct.var_f2b8977772330320 = struct.var_d3a06e057eb576c0;
    struct.var_b93fbd33bb0d0a2c = struct.var_50da18834547334c;
    // the built weapon and its full name
    struct.loadoutsecondaryobject = struct.var_9dcef9a8722c3abb;
    struct.loadoutsecondaryfullname = struct.var_441e64c50e9d846a;

    struct.loadouttertiary = "sat_me_knife";
    struct.var_c6ea1bb7cfd9e16e = [];
    struct.var_d957b896dcfa75ed = [];
    struct.var_6f4ac9993a146618 = [];
    struct.loadouttertiarycamo = "camo_none";
    struct.loadouttertiaryreticle = "none";
    struct.loadouttertiaryvariantid = -1;
    struct.var_ed9b3d4420e4e620 = undefined;
    struct.var_c3c185cb12ccad46 = undefined;
    struct.var_de6bc6d1e7c111ea = undefined;
    struct.var_ea6fecf8edebaf61 = undefined;
    struct.var_d3a06e057eb576c0 = undefined;
    struct.var_50da18834547334c = undefined;
    struct.var_9dcef9a8722c3abb = weapon::buildweapon( "sat_me_knife" );
    struct.var_441e64c50e9d846a = getcompleteweaponname( struct.var_9dcef9a8722c3abb );
}

function private is_gun( ref )
{
    return isdefined( ref ) && isstring( ref ) && ref != "none" && ref != "" && !issubstr( ref, "_me_" );
}

function private on_spawned( params )
{
    if ( !isplayer( self ) || isbot( self ) || !utility::iszm() )
    {
        return;
    }

    self notify( #"asg_restart" );
    self thread check_slot();
}

function private check_slot()
{
    level endon( #"game_ended" );
    self endon( #"death" );
    self endon( #"disconnect" );
    self endon( #"asg_restart" );
    self.asg_i = 0;

    while ( !isdefined( self.var_c7bccb68d21bc6bb ) && self.asg_i < 50 )
    {
        self.asg_i++;
        wait 0.05;
    }

    self.asg_class = self.var_c7bccb68d21bc6bb;

    if ( !isdefined( self.asg_class ) || !isdefined( self.asg_class.loadouttertiary ) )
    {
        return;
    }

    if ( is_mw( self.asg_class.loadouttertiary ) && ( !isdefined( self.asg_class.loadoutsecondary ) || self.asg_class.loadoutsecondary == "none" ) )
    {
        self.asg_class.loadoutsecondary = self.asg_class.loadouttertiary;
        self.asg_class.loadoutsecondaryattachments = self.asg_class.var_c6ea1bb7cfd9e16e;
        self.asg_class.loadoutsecondarycamo = self.asg_class.loadouttertiarycamo;
        self.asg_class.loadoutsecondaryvariantid = self.asg_class.loadouttertiaryvariantid;
    }

    // only for a class with a gun in the Melee slot; anything else stays the game's business
    if ( !is_gun( self.asg_class.loadouttertiary ) && !isdefined( self.asg_moved ) )
    {
        return;
    }

    self.asg_fixes = 0;
    self.asg_last = "";
    self.asg_told = -1;
    self.asg_i = 0;

    // The gun can land on the melee button when it is given, but also later, after
    // a weapon switch or a pickup. So keep looking for the whole life.
    while ( true )
    {
        self free_melee_button();

        // after 6 s, and again whenever something had to be put right (at most 10 times)
        if ( self.asg_i >= 60 && self.asg_told != self.asg_fixes && self.asg_fixes < 10 )
        {
            self.asg_told = self.asg_fixes;
            self save_notes();
        }

        self.asg_i++;
        wait 0.1;
    }
}

// A gun on the melee button (R3): put the standard knife there, as in a normal
// match, and make the gun an ordinary weapon again.
function private free_melee_button()
{
    self.asg_melee = self getweaponmeleeslot();

    if ( !isdefined( self.asg_melee ) || isnullweapon( self.asg_melee ) || !isdefined( self.asg_melee.basename ) || istrue( self.asg_melee.ismelee ) || issubstr( self.asg_melee.basename, "_me_" ) || issubstr( self.asg_melee.basename, "fists" ) || !self holds( self.asg_melee.basename ) )
    {
        return;
    }

    self.asg_gun = self.asg_melee;
    self.asg_last = self.asg_gun.basename;
    self.asg_knife = weapon::buildweapon( "sat_me_knife" );

    if ( !self hasweapon( self.asg_knife ) )
    {
        self giveweapon( self.asg_knife );
    }

    // the game's own way to set the melee weapon; it also stops treating the gun as one
    self weapon::function_b4c9549dee5d0fc5( self.asg_knife );
    self assignweaponprimaryslot( self.asg_gun );
    self.asg_fixes++;
}

function private holds( basename )
{
    self.asg_list = self getweaponslistprimaries();
    self.asg_j = 0;

    while ( self.asg_j < self.asg_list.size )
    {
        if ( self.asg_list[ self.asg_j ].basename == basename )
        {
            return true;
        }

        self.asg_j++;
    }

    return false;
}

function private save_notes()
{
    self.asg_list = self getweaponslistprimaries();
    self.asg_held = "";
    self.asg_j = 0;

    while ( self.asg_j < self.asg_list.size )
    {
        self.asg_held = self.asg_held + self.asg_list[ self.asg_j ].basename + " ";
        self.asg_j++;
    }

    self.asg_melee = self getweaponmeleeslot();
    self.asg_button = "none";

    if ( isdefined( self.asg_melee ) && !isnullweapon( self.asg_melee ) )
    {
        self.asg_button = self.asg_melee.basename;
    }

    nengine_store_set( "add_second_gun", "slot1", "" + self.asg_class.loadoutprimary );
    nengine_store_set( "add_second_gun", "slot2", "" + self.asg_class.loadoutsecondary );
    nengine_store_set( "add_second_gun", "melee", "" + self.asg_class.loadouttertiary );
    nengine_store_set( "add_second_gun", "class_hook_calls", isdefined( level.asg_calls ) ? level.asg_calls : 0 );
    nengine_store_set( "add_second_gun", "moved_to_secondary", isdefined( self.asg_moved ) );
    nengine_store_set( "add_second_gun", "taken_off_melee_times", self.asg_fixes );
    nengine_store_set( "add_second_gun", "taken_off_melee_last", self.asg_last );
    nengine_store_set( "add_second_gun", "melee_button_now", self.asg_button );
    nengine_store_set( "add_second_gun", "held", self.asg_held );
    nengine_store_save( "add_second_gun", "state" );
}

function private is_mw( ref )
{
    return isstring( ref ) && ( issubstr( ref, "iw9_" ) || issubstr( ref, "jup_" ) );
}

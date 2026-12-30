// No Gum Cooldown
// Removes the wait between uses of the GobbleGum machine, and keeps every use
// free, as the game does once its own timer has run out.
//
// Kronos-compiled scripts lose values kept in local variables, so everything
// here lives on level.ngc_* or on the player.
// Diagnostics: kronos\no_gum_cooldown\state.json.

#namespace zm_no_gum_cooldown;

function private autoexec init()
{
    level.ngc_cleared = 0;
    level thread clear_cooldowns();
}

function private clear_cooldowns()
{
    while ( true )
    {
        level.ngc_i = 0;

        while ( isdefined( level.players ) && level.ngc_i < level.players.size )
        {
            clear_cooldown( level.players[ level.ngc_i ] );
            level.ngc_i++;
        }

        waitframe();
    }
}

function private clear_cooldown( player )
{
    // var_71280c614e54bce2 = uses since the last reset; it sets the price and the limit.
    if ( !isdefined( player ) || !isdefined( player.bgb_cooldown ) || !isdefined( player.var_71280c614e54bce2 ) )
    {
        return;
    }

    if ( player.bgb_cooldown < 0 && player.var_71280c614e54bce2 == 0 )
    {
        return;
    }

    // The game's timer thread sees the finished value and ends by itself.
    if ( player.bgb_cooldown >= 0 )
    {
        level.ngc_cleared++;
        nengine_store_set( "no_gum_cooldown", "cooldowns_cleared", level.ngc_cleared );
        nengine_store_save( "no_gum_cooldown", "state" );
    }

    player.bgb_cooldown = -1;
    player.var_71280c614e54bce2 = 0;
}

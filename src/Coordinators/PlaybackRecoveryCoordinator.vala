/**
 * SPDX-FileCopyrightText: Copyright © 2026 <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file PlaybackRecoveryCoordinator.vala
 */

using Tuner.Controllers;
using Tuner.Ext;
using Tuner.Events;
using Tuner.Models;

namespace Tuner.Coordinators {

	/**
	 * @brief Coordinates restart-after-outage playback behavior.
	 */
	public class PlaybackRecoveryCoordinator : GLib.Object
	{
		/** @brief The application context */
		private AppContext _app;
		/** @brief The event bus: the connection and the player state */
		private AppEventBus _events;
		/** @brief The player, which is restarted */
		private PlayerController _player;
		/** @brief The settings: whether to restart after an outage */
		private Settings _settings;

		/** @brief A station was playing when the network went, so it is restarted when it comes back */
		private bool _was_playing_before_offline = false;
		/** @brief Follows the network going and coming back; 0 when not connected */
		private ulong _connectivity_handler_id = 0;
		/** @brief Follows the player state; 0 when not connected */
		private ulong _player_state_handler_id = 0;


		/**
			* @brief Creates a playback recovery coordinator.
			*
			* @param app Application context used for connectivity state checks.
			* @param events App-level event bus used for connectivity changes.
			* @param player Player controller used to inspect and restart playback.
			* @param settings Application settings controlling recovery behavior.
			*/
		public PlaybackRecoveryCoordinator (
			AppContext app,
			AppEventBus events,
			PlayerController player,
			Settings settings
		) 
		{
			Object();
			_app = app;
			_events = events;
			_player = player;
			_settings = settings;

			_connectivity_handler_id = _events.connectivity_changed_sig.connect((is_online ) => {
				on_connectivity_changed(is_online );
			});

			_player_state_handler_id = _events.player_state_changed_sig.connect((station, state) => {
				on_player_state_changed(station, state);
			});
		} // PlaybackRecoveryCoordinator


		/**
			* @brief Handles connectivity transitions for playback recovery.
			*
			* On offline transition, remembers whether playback was active.
			* On online transition, optionally restarts playback if enabled.
			*
			* @param is_online True when app has network connectivity.
			* @param is_offline True when app has no network connectivity.
			*/
		private void on_connectivity_changed(bool is_online )
		{
			if (is_online)
			{
				bool already_playing = _player.player_state == StreamPlayer.State.PLAYING
					|| _player.player_state == StreamPlayer.State.BUFFERING;
				if (_settings.play_restart && _was_playing_before_offline && _player.can_play() && !already_playing)
					_player.play_station(_player.station);
				_was_playing_before_offline = false;
			}
			else
			{
				_was_playing_before_offline = _was_playing_before_offline
					|| _player.player_state == StreamPlayer.State.PLAYING
					|| _player.player_state == StreamPlayer.State.BUFFERING;
			}
		} // on_connectivity_changed


		/**
			* @brief Tracks player state to refine recovery decisions.
			*
			* @param station Current station associated with the state change.
			* @param state Current player state.
			*/
		private void on_player_state_changed(Station station, StreamPlayer.State state)
		{
			if (state == StreamPlayer.State.PLAYING || state == StreamPlayer.State.BUFFERING)
				_was_playing_before_offline = true;

			if (_app.is_online && state == StreamPlayer.State.STOPPED)
				_was_playing_before_offline = false;
		} // on_player_state_changed


		/**
			* @brief Disconnects coordinator signal handlers and releases resources.
			*/
		public override void dispose()
		{
			if (_connectivity_handler_id > 0)
			{
				_events.disconnect(_connectivity_handler_id);
				_connectivity_handler_id = 0;
			}

			if (_player_state_handler_id > 0)
			{
				_events.disconnect(_player_state_handler_id);
				_player_state_handler_id = 0;
			}

			base.dispose();
		} // dispose
	} // PlaybackRecoveryCoordinator
} // Tuner.Coordinators

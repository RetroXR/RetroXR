#!/usr/bin/env python3
"""The consoles, controllers and plugs RetroXR ships that are RetroXR-models' own unbranded ones
(their mobile_clean exports): the NES, the PlayStation, the Atari 2600 with its cartridge, the
Dreamcast, the Genesis, the Nintendo 64 controller and the Super NES Mouse, with what plugs into
them. The N64 and the 64DD are prepare_n64_hardware.py's.

Each is joined to be cheap to draw: the parts that never move go into one mesh, a surface per
material, and the flat-colored materials share a few (Parts, Gloss, Metal, Case) with the color
on the vertices. What moves keeps its node, its name and its hinge, and so do the empties the
game's scripts and the mods read a socket's or a seat's place off.

The PlayStation controllers' controls are turned with the face they sit in, and the game presses
a control along its parent's axes: they hang from a node, Face, that leans as they do.

No marks. The exports are unbranded, and what they still carried is taken out here:
  * the PlayStation's rating label has two UL marks and their listing, and its maker's address;
  * the NES's underside has the real customer service number;
  * the memory card's board is a picture with the maker's name on the chip: it is flat color;
  * the Dreamcast's rating label has a testing laboratory's listing and its maker's patents, its
    bar code a real console's serial number; its Broadband Adapter has the FCC's mark and a network
    address in its maker's range;
  * the Super NES Mouse's second sticker is the CE mark and its maker's address: left off, and
    PATENTS PENDING is painted off the first, as PAT.PEND. is off the N64 controller's label;
  * the paddle's label has its maker's drawing of two rackets: the word stays;
  * what only a clear shell shows (the boards inside the controllers) is left out.
--verify reads the written files back and fails if any of that is there.

    python Tools/glb/prepare_unbranded_shells.py [--src ~/retroxr-models] [--only nes_console] [--verify]
"""
from __future__ import annotations

import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from prepare_n64_hardware import (Out, accessor, flat, joined, pixels, read_glb, worlds,  # noqa: E402
                                  write_images)

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASSETS = os.path.join(REPO, "RetroXR", "imported-assets")

# What is painted over, as fractions of its picture (left, top, right, bottom), with the color
# just outside the box's top left corner, or the one GROUND gives its picture.
MARKS = {
    "ps1_decals_scph1001_clean": [(0.222, 0.142, 0.381, 0.2285),   # the UL marks and their listing
                                  (0.0165, 0.513, 0.366, 0.540)],  # the maker's address
    "underside_clean": [(0.035, 0.885, 0.36, 0.972)],              # the customer service number
    "bottom_label_clean": [(0.68, 0.115, 0.955, 0.213),            # the listing
                           (0.025, 0.846, 0.70, 0.930)],           # the patents
    "barcode_label": [(0.26, 0.69, 0.74, 0.89)],                   # a console's serial number
    "label_bba_clean": [(0.83, 0.08, 0.96, 0.52)],                 # the FCC's mark
    "mac_sticker": [(0.27, 0.72, 0.73, 0.95)],                     # a network address
    "label": [(0.585, 0.095, 0.875, 0.905)],                       # the rackets and the ball
    "rating_label_clean": [(0.045, 0.765, 0.63, 0.885)],           # PATENTS PENDING
    "N64C_label_clean_normal": [(0.385, 0.08, 0.64, 0.34)],        # PAT.PEND., molded
}

GROUND = {"N64C_label_clean_normal": (128, 128, 255), "label": (14, 14, 15)}

# image in the source: (file, width; None = as it is, is a normal map, High Quality), as in
# prepare_n64_hardware.py.
#
# parts: (node, its parent, what is baked into it). None for the last is an empty, kept where it
# is; MIDDLE an empty at the middle of a mesh that is itself baked into another part; three numbers
# an empty at that place, in the export's frame.
#
# same: a material drawn as another. drop: (node, material) pairs left out. roll: the whole model
# is turned half round its Z.
MIDDLE = "middle"

KINDS: dict[str, dict] = {
    "nes_console": {
        "src": "nintendo/nes/console/exports/nes_console_mobile_clean.glb",
        "dir": "consoles/nes", "file": "nes_console.glb", "root": "NES",
        "images": {"grain_normal": ("nes_console_grain_normal.png", 128, True, False),
                   "underside_clean": ("nes_console_underside.png", None, False, False)},
        "shared": {"Parts": (0.0, 0.7, 0.8), "Metal": (0.8, 0.38, 0.7)},
        "goes": {"NES_Ink": "Parts", "NES_Switch": "Parts", "NES_JackRed": "Parts", "NES_JackYellow": "Parts",
                 "NES_JackWhite": "Parts", "NES_Black": "Parts", "NES_Bay": "Parts", "NES_PinCarrier": "Parts",
                 "NES_Plate": "Parts", "NES_Feet": "Parts", "NES_Metal": "Metal"},
        "parts": [("NesDeck", "", ["NesDeck", "JackYellow", "JackRed", "RfJack"]),
                  ("NesCradle", "", ["NesCradle"]),
                  ("NesLidPivot", "", None), ("NesLid", "NesLidPivot", ["NesLid"]),
                  ("ButtonPower", "", ["ButtonPower"]), ("ButtonReset", "", ["ButtonReset"]),
                  ("PowerLight", "", ["PowerLight"]), ("ChannelKnob", "", ["ChannelKnob"]),
                  ("JackYellow", "", MIDDLE), ("JackRed", "", MIDDLE),
                  ("CartAnchor", "", None), ("Port1Anchor", "", None), ("Port2Anchor", "", None),
                  ("RfAnchor", "", None), ("ChannelAnchor", "", None), ("AcAdapterAnchor", "", None)],
    },
    "nes_controller": {
        "src": "nintendo/nes/controller/exports/nes_controller_mobile_clean.glb",
        "dir": "controllers/nes", "file": "nes_controller.glb", "root": "NESController",
        "images": {"plaque_normal_clean_1024": ("nes_controller_plaque_normal.png", 512, True, True),
                   "faceplate_clean_1024": ("nes_controller_faceplate.png", 1024, False, True),
                   "faceplate_normal_1024": ("nes_controller_faceplate_normal.png", 1024, True, False)},
        "shared": {"Parts": (0.0, 0.6, 0.1)},
        "goes": {"Cord": "Parts", "SheetEdge": "Parts"},
        "parts": [("Body", "", ["Body"])]
        + [(n, "", [n]) for n in ("BtnA", "BtnB", "BtnSelect", "BtnStart", "DPad")]
        + [("DPadPivot", "", None), ("CableAnchor", "", None)],
    },
    "nes_plug": {
        "src": "nintendo/nes/controller-plug/exports/nes_controller_plug_mobile_clean.glb",
        "dir": "controllers/nes", "file": "nes_plug.glb", "root": "NESControllerPlug",
        "images": {"grain_normal": ("nes_plug_grain_normal.png", 128, True, False)},
        "shared": {"Parts": (0.0, 0.42, 0.1)},
        "goes": {"NESPlug_Gloss": "Parts", "NESPlug_Cord": "Parts"},
        "parts": [("Plug", "", ["Plug"]), ("CordExit", "", None)],
    },
    "ps1_console": {
        "src": "sony/ps1/console/exports/ps1_scph1001_mobile_clean.glb",
        "dir": "consoles/playstation", "file": "ps1_console.glb", "root": "PlayStation",
        "images": {"ps1_decals_scph1001_clean": ("ps1_console_decals.png", None, False, True)},
        "shared": {"Case": (0.0, 0.63, 0.5), "Parts": (0.0, 0.6, 0.5), "Gloss": (0.0, 0.4, 0.7), "Metal": (0.75, 0.33, 0.7)},
        "goes": {"PS1_Shell": "Case", "PS1_Shell_Lower": "Case", "PS1_Port_Insert": "Parts", "PS1_Inlet": "Parts",
                 "PS1_Socket": "Parts", "PS1_Rubber": "Parts", "PS1_Drive_Matte": "Parts", "PS1_Drive": "Gloss",
                 "PS1_Lens": "Gloss", "PS1_Button": "Gloss", "PS1_Connector": "Gloss", "PS1_Metal": "Metal",
                 "PS1_Contacts": "Metal"},
        "parts": [("Body", "", ["UpperCase", "LowerCase", "Ports", "DriveDeck", "LaserSled", "ParallelPortCover"]),
                  ("DiscLid", "", ["DiscLid"]), ("Spindle", "", ["Spindle"]),
                  ("ButtonPower", "", ["ButtonPower"]), ("ButtonReset", "", ["ButtonReset"]),
                  ("ButtonOpen", "", ["ButtonOpen"]), ("PowerLED", "", ["PowerLED"]),
                  ("MemoryCardFlap1", "", ["MemoryCardFlap1"]), ("MemoryCardFlap2", "", ["MemoryCardFlap2"])]
        + [(n, "", None) for n in ("DiscSeat", "ControllerPort1", "ControllerPort2", "MemoryCardSlot1", "MemoryCardSlot2",
                                   "VideoOutPort", "AudioOutLPort", "AudioOutRPort", "SerialPortSeat", "ACInPort")],
    },
    "ps1_pad": {
        "src": "sony/ps1/controller/exports/ps1_controller_mobile_clean.glb",
        "dir": "controllers/playstation", "file": "ps1_pad.glb", "root": "PS1Controller",
        "images": {"decals_clean_1024": ("ps1_pad_decals.png", 512, False, True),
                   "label_clean_cut_normal_1024": ("ps1_pad_label_normal.png", 512, True, True),
                   "grain_normal_512": ("ps1_pad_grain_normal.png", 256, True, False)},
        "shared": {}, "goes": {},
        "parts": [("Body", "", ["Shell", "Label", "Prints"]), ("Face", "", "DPad")]
        + [(n, "Face", [n]) for n in ("BtnCross", "BtnCircle", "BtnSquare", "BtnTriangle", "BtnSelect", "BtnStart",
                                      "BtnL1", "BtnR1", "BtnL2", "BtnR2", "DPad")]
        + [("DPadPivot", "Face", None), ("CableAnchor", "", None)],
    },
    "ps1_dualshock": {
        "src": "sony/ps1/dualshock/exports/ps1_dualshock_mobile_clean.glb",
        "dir": "controllers/playstation", "file": "ps1_dualshock.glb", "root": "PS1DualShock",
        "images": {"decals_clean_1024": ("ps1_dualshock_decals.png", 512, False, True),
                   "label_clean_cut_normal_1024": ("ps1_dualshock_label_normal.png", 256, True, True),
                   "grain_normal_512": ("ps1_pad_grain_normal.png", 256, True, False),
                   "stick_pebble_normal_512": ("ps1_dualshock_stick_normal.png", 128, True, False)},
        "shared": {}, "goes": {},
        "parts": [("Body", "", ["Shell", "Label", "Prints"]), ("Face", "", "DPad")]
        + [(n, "Face", [n]) for n in ("BtnCross", "BtnCircle", "BtnSquare", "BtnTriangle", "BtnSelect", "BtnStart",
                                      "BtnL1", "BtnR1", "BtnL2", "BtnR2", "BtnAnalog", "AnalogLED", "DPad", "StickL", "StickR")]
        + [(n, "Face", None) for n in ("DPadPivot", "StickLPivot", "StickRPivot")] + [("CableAnchor", "", None)],
    },
    "ps1_plug": {
        "src": "sony/ps1/controller-plug/exports/ps1_controller_plug_mobile_clean.glb",
        "dir": "controllers/playstation", "file": "ps1_plug.glb", "root": "PS1ControllerPlug",
        "images": {"grain_normal": ("ps1_plug_grain_normal.png", 128, True, False),
                   "molded_clean_normal_512": ("ps1_plug_molded_normal.png", 512, True, False)},
        "shared": {"Parts": (0.0, 0.55, 0.3)},
        "goes": {"PS1P_Dark": "Parts", "PS1P_Nose": "Parts", "PS1P_Cord": "Parts"},
        "parts": [("Plug", "", ["Plug"]), ("CordExit", "", None)],
    },
    "ps1_memory_card": {
        "src": "sony/ps1/memory-card/exports/ps1_memory_card_mobile_clean.glb",
        "dir": "consoles/playstation", "file": "ps1_memory_card.glb", "root": "PS1MemoryCard",
        "images": {"grain_normal": ("ps1_memory_card_grain_normal.png", 128, True, False),
                   "sticker_color": ("ps1_memory_card_sticker.png", None, False, False),
                   "sticker_mr": ("ps1_memory_card_sticker_orm.png", None, False, False),
                   "prints_clean_1024": ("ps1_memory_card_prints.png", 1024, False, True),
                   "molded_clean_normal_512": ("ps1_memory_card_molded_normal.png", 512, True, False)},
        "shared": {"Parts": (0.0, 0.6, 0.9), "Metal": (0.65, 0.33, 0.7)},
        "goes": {"PS1MC_Board": "Parts", "PS1MC_Chip": "Parts", "PS1MC_Label": "Parts", "PS1MC_Polish": "Parts",
                 "PS1MC_Gold": "Metal", "PS1MC_Tin": "Metal", "PS1MC_Screw": "Metal"},
        # The board's solder mask, in the middle of its picture.
        "paint": {"PS1MC_Board": (0.111, 0.139, 0.068)},
        "parts": [("Body", "", ["MemoryCard", "Label", "Board"]), ("LabelAnchor", "", None)],
    },
    "a2600_console": {
        "src": "atari/2600/console/exports/a2600_console_mobile_clean.glb",
        "dir": "consoles/atari_2600", "file": "atari_2600_console.glb", "root": "Atari2600",
        "images": {"grain_normal": ("atari_2600_console_grain_normal.png", 128, True, False),
                   "rear": ("atari_2600_console_rear.png", 1128, False, True),
                   "wood_clean": ("atari_2600_console_wood.png", 1592, False, True),
                   "bezel_clean": ("atari_2600_console_bezel.png", 2072, False, True)},
        "shared": {"Metal": (0.78, 0.32, 0.65)},
        "goes": {"A26C_PortMetal": "Metal", "A26C_LeverPost": "Metal"},
        "same": {"A26C_Ribs": "A26C_Case", "A26C_Feet": "A26C_Slider"},
        # The cut end of the fixed TV cable: the game's 2600 has phono sockets.
        "drop": [("Console_Body", "A26C_Cable")],
        "parts": [("Body", "", ["Console_Body"])]
        + [(n, "", [n]) for n in ("Switch_Power", "Switch_TVType", "Switch_LeftDifficulty", "Switch_RightDifficulty",
                                  "Switch_GameSelect", "Switch_GameReset")]
        + [(n, "", None) for n in ("SlotMouth", "Port1Anchor", "Port2Anchor", "CableAnchor")]
        # POWER ADAPTER's mouth, by the name SystemPower looks for (the export's PowerAnchor).
        + [("DCInPort", "", (0.0, 0.0275, -0.1136))],
    },
    "a2600_cart": {
        "src": "atari/2600/cart/exports/locked/atari2600_cart_locked_mobile_clean.glb",
        "dir": "carts/atari_2600", "file": "atari_2600_cart.glb", "root": "Atari2600Cart",
        "images": {"grain_normal": ("atari_2600_cart_grain_normal.png", 128, True, False)},
        "shared": {}, "goes": {}, "same": {},
        "parts": [(n, "", [n]) for n in ("Cartridge", "Label", "LabelTop")],
    },
    "a2600_joystick": {
        "src": "atari/2600/joystick/exports/black/a2600_cx40_joystick_black_mobile_clean.glb",
        "dir": "controllers/atari_2600", "file": "atari_2600_cx40.glb", "root": "AtariCX40",
        "images": {"grain_normal": ("atari_2600_grain_normal.png", 128, True, False)},
        "shared": {}, "goes": {}, "same": {"CX40_Ticks": "CX40_Ring", "CX40_Cord": "CX40_Ring"},
        "parts": [("Body", "", ["Body"]), ("Stick", "", ["Stick"]), ("Button", "", ["Button"]), ("CordExit", "", None)],
    },
    "a2600_paddle": {
        "src": "atari/2600/paddles/exports/a2600_cx30_paddle_mobile_clean.glb",
        "dir": "controllers/atari_2600", "file": "atari_2600_cx30.glb", "root": "AtariCX30Paddle",
        "images": {"grain_normal": ("atari_2600_grain_normal.png", 128, True, False),
                   "label": ("atari_2600_cx30_label.png", 676, False, True)},
        "shared": {}, "goes": {}, "same": {},
        "parts": [("Body", "", ["Body"]), ("KnobPivot", "", None), ("Knob", "KnobPivot", ["Knob"]),
                  ("ButtonPivot", "", None), ("Button", "ButtonPivot", ["Button"]), ("CordExit", "", None)],
    },
    "a2600_joystick_plug": {
        "src": "atari/2600/controller-plug/exports/joystick/a2600_controller_plug_joystick_mobile_clean.glb",
        "dir": "controllers/atari_2600", "file": "atari_2600_plug_cx40.glb", "root": "Atari2600ControllerPlug",
        "images": {"grain_normal": ("atari_2600_grain_normal.png", 128, True, False)},
        "shared": {}, "goes": {}, "same": {"A26P_Cord": "A26P_Nose"},
        "parts": [("Plug", "", ["Plug"]), ("CordExit", "", None)],
    },
    "a2600_paddle_plug": {
        "src": "atari/2600/controller-plug/exports/paddle/a2600_controller_plug_paddle_mobile_clean.glb",
        "dir": "controllers/atari_2600", "file": "atari_2600_plug_paddle.glb", "root": "Atari2600ControllerPlug",
        "images": {"grain_normal": ("atari_2600_grain_normal.png", 128, True, False)},
        "shared": {}, "goes": {}, "same": {"A26P_Cord": "A26P_Nose"},
        "parts": [("Plug", "", ["Plug"]), ("CordExit", "", None)],
    },
    "dreamcast_console": {
        "src": "sega/dreamcast/console/exports/dreamcast_mobile_clean.glb",
        "dir": "consoles/dreamcast", "file": "dreamcast_console.glb", "root": "Dreamcast",
        "images": {"grain_normal": ("dreamcast_grain_normal.png", 128, True, False),
                   "bottom_label_clean": ("dreamcast_console_label.png", None, False, False),
                   "barcode_label": ("dreamcast_console_barcode.png", 360, False, False)},
        "shared": {"Gloss": (0.0, 0.25, 0.9), "Metal": (0.95, 0.31, 0.7)},
        "goes": {"DC_Badge": "Gloss", "DC_Gem": "Gloss", "DC_Contact": "Metal", "DC_Screw": "Metal"},
        "same": {"DC_Rubber": "DC_PortBlack"},
        # Not "Shell": that is what the game calls the whole of it.
        "parts": [("Case", "", ["Shell"]), ("Lid", "", ["Lid"]), ("PowerButton", "", ["PowerButton"]),
                  ("OpenButton", "", ["OpenButton"]), ("PowerLED", "", ["PowerLamp"])]
        + [(n, "", None) for n in ("PortAAnchor", "PortBAnchor", "PortCAnchor", "PortDAnchor", "AvOutAnchor",
                                   "SerialAnchor", "AcInAnchor", "BaySeat")],
    },
    "dreamcast_modem": {
        "src": "sega/dreamcast/network-adapter/exports/modem/dc_network_adapter_modem_mobile_clean.glb",
        "dir": "consoles/dreamcast", "file": "dreamcast_modem.glb", "root": "DCNetworkAdapter",
        "images": {"grain_normal": ("dreamcast_grain_normal.png", 128, True, False),
                   "caution_label": ("dreamcast_modem_label.png", 700, False, False)},
        "shared": {"Metal": (0.85, 0.36, 0.7)},
        "goes": {n: "Metal" for n in ("DCNA_Shield", "DCNA_Gold", "DCNA_PlugShell", "DCNA_Screw")},
        "same": {"DCNA_Clip": "DCNA_Body"},
        "parts": [("Adapter", "", ["Adapter"]), ("LinePort", "", None)],
    },
    "dreamcast_bba": {
        "src": "sega/dreamcast/network-adapter/exports/bba/dc_network_adapter_bba_mobile_clean.glb",
        "dir": "consoles/dreamcast", "file": "dreamcast_broadband_adapter.glb", "root": "DCNetworkAdapter",
        "images": {"grain_normal": ("dreamcast_grain_normal.png", 128, True, False),
                   "label_bba_clean": ("dreamcast_broadband_adapter_label.png", 932, False, False),
                   "mac_sticker": ("dreamcast_broadband_adapter_barcode.png", 524, False, False)},
        "shared": {"Metal": (0.85, 0.36, 0.7)},
        "goes": {n: "Metal" for n in ("DCNA_Shield", "DCNA_Gold", "DCNA_PlugShell", "DCNA_Screw")},
        "same": {"DCNA_Clip": "DCNA_Body"},
        "parts": [("Adapter", "", ["Adapter"]), ("LanPort", "", None)],
    },
    "genesis_console": {
        "src": "sega/genesis/console-2/exports/us/genesis2_us_mobile_clean.glb",
        "dir": "consoles/genesis", "file": "genesis_console.glb", "root": "Genesis2",
        "images": {"grain_normal": ("genesis_console_grain_normal.png", 128, True, False),
                   "labels_clean": ("genesis_console_contacts.png", 512, False, False)},
        # The black plastics are two finishes, near black: a bright vertex color would leave them
        # two or three of its 255 steps.
        "shared": {"Gloss": (0.0, 0.1, 0.011), "Parts": (0.0, 0.45, 0.041)},
        "goes": {"GEN2_Button": "Gloss", "GEN2_Reset": "Gloss", "GEN2_Channel": "Gloss", "GEN2_Dome": "Gloss",
                 "GEN2_Tab": "Gloss", "GEN2_Plate": "Parts", "GEN2_Port": "Parts", "GEN2_Feet": "Parts", "GEN2_Flap": "Parts"},
        "same": {},
        # What was printed there is gone from the picture, and left dark gray cards on the black.
        "drop": [("Genesis2Body", "GEN2_Labels")],
        "parts": [("Body", "", ["Genesis2Body"]), ("ButtonPower", "", ["ButtonPower"]), ("ButtonReset", "", ["ButtonReset"]),
                  ("PowerLight", "", ["PowerLight"]), ("SlotFlapFront", "", ["SlotFlapFront"]),
                  ("SlotFlapRear", "", ["SlotFlapRear"]), ("EdgeCover", "", ["EdgeCover"]),
                  ("ExpansionLid", "", ["ExpansionLid"]), ("ExpansionBoard", "", ["ExpansionBoard"])]
        + [(n, "", None) for n in ("CartAnchor", "Port1Anchor", "Port2Anchor", "AvOutAnchor", "DCInPort", "ExpansionAnchor")],
    },
    "n64_controller": {
        "src": "nintendo/n64/controller/exports/n64_controller_mobile_clean.glb",
        "dir": "controllers/n64", "file": "n64_controller.glb", "root": "N64Controller",
        "images": {"N64C_lod0_clean_normal": ("n64_controller_normal.png", None, True, False),
                   "N64C_lod0_clean_ao": ("n64_controller_ao.png", 1024, False, False),
                   "N64C_label_clean_normal": ("n64_controller_label_normal.png", None, True, False)},
        "shared": {}, "goes": {}, "same": {},
        "parts": [("Body", "", ["ShellTop", "ShellBottom", "Label_Plate", "PakConnector", "PakConnector_Insert",
                                "PakConnector_Screws", "PakLatch", "Screws", "StickGate"])]
        + [(n, "", [n]) for n in ("Btn_A", "Btn_B", "Btn_C_Up", "Btn_C_Down", "Btn_C_Left", "Btn_C_Right", "Btn_L", "Btn_R",
                                  "Btn_Start", "Btn_Z", "DPad", "Stick")]
        + [(n, "", None) for n in ("DPadPivot", "StickPivot", "CableAnchor", "PakSeat")],
    },
    "n64_plug": {
        "src": "nintendo/n64/controller-plug/exports/n64_controller_plug_mobile_clean.glb",
        "dir": "controllers/n64", "file": "n64_plug.glb", "root": "N64ControllerPlug",
        "images": {"grain_normal": ("n64_plug_grain_normal.png", 128, True, False)},
        "shared": {}, "goes": {}, "same": {"CtrlPlug_Dark": "CtrlPlug_Black"},
        # The N64's sockets hold a plug's +Y downward, and the export's is the flat side.
        "roll": True,
        # The cord's end, inside the neck: the export's own anchor is the neck's end face.
        "parts": [("Plug", "", ["Plug"]), ("CordExit", "", (0.0, -0.0016, -0.0330))],
    },
    "snes_mouse": {
        "src": "nintendo/snes/mouse/exports/snes_mouse_mobile_clean.glb",
        "dir": "controllers/snes-mouse", "file": "snes_mouse.glb", "root": "SnesMouse",
        "images": {"grain_normal": ("snes_mouse_grain_normal.png", 128, True, False),
                   "rating_label_clean": ("snes_mouse_label.png", None, False, False)},
        "shared": {"Parts": (0.0, 0.6, 0.7)},
        "goes": {n: "Parts" for n in ("SNSM_Plate", "SNSM_Smooth", "SNSM_Seam", "SNSM_Well", "SNSM_Feet", "SNSM_Screw", "SNSM_Ball")},
        "same": {},
        "drop": [("Body", "SNSM_CeLabel")],
        "parts": [("Body", "", ["Body", "Ball", "BallCover"]), ("LeftButton", "", ["LeftButton"]),
                  ("RightButton", "", ["RightButton"]), ("CordExit", "", None)],
    },
    "snes_plug": {
        "src": "nintendo/snes/controller-plug/exports/snes_controller_plug_clean.glb",
        "dir": "controllers/snes-mouse", "file": "snes_plug.glb", "root": "SNESControllerPlug",
        "images": {"plug_atlas_clean_512_normal": ("snes_plug_normal.png", None, True, False),
                   "plug_atlas_clean_512_color": ("snes_plug_color.png", 256, False, False),
                   "plug_atlas_clean_512_mr": ("snes_plug_orm.png", 256, False, False)},
        "shared": {}, "goes": {}, "same": {},
        "parts": [("Plug", "", ["Plug"]), ("CordExit", "", None)],
    },
}
# Never in a written file: what a clear shell alone shows, and the pictures of real boards.
INSIDE = {"InnerTop", "InnerBottom", "Interior"}
BOARDS = {"board_1024", "pcb_clean", "N64C_board_clean"}
# Pictures nothing is drawn with: the label's shading, which its normals already carry, and the
# mouse's CE sticker, whose faces are dropped.
UNUSED = {"N64C_label_clean_ao", "ce_label_clean"}


def clean(name: str, img: Image.Image) -> Image.Image:
    img = img.copy()
    for part in MARKS.get(name, []):
        box = pixels(part, img.size)
        ground = GROUND.get(name)
        img.paste(ground[:len(img.getbands())] if ground else img.getpixel((box[0] - 2, box[1] - 2)), box)
    return img


def placed(m: np.ndarray) -> dict:
    """A node's translation and rotation (no part here is scaled)."""
    out: dict = {}
    if np.abs(m[:3, 3]).max() > 1e-9:
        out["translation"] = [float(x) for x in m[:3, 3]]
    r = m[:3, :3]
    if not np.allclose(r, np.eye(3), atol=1e-7):
        w = np.sqrt(max(0.0, 1.0 + np.trace(r))) / 2.0
        if w < 1e-3:
            raise SystemExit("a part is turned half round: bake the turn into its mesh")
        q = [(r[2, 1] - r[1, 2]) / (4 * w), (r[0, 2] - r[2, 0]) / (4 * w), (r[1, 0] - r[0, 1]) / (4 * w), w]
        out["rotation"] = [float(x) for x in q]
    return out


def make(kind: str, models: str) -> None:
    k = KINDS[kind]
    src, blob = read_glb(os.path.join(models, *k["src"].split("/")))
    out_dir = os.path.join(ASSETS, *k["dir"].split("/"))
    os.makedirs(out_dir, exist_ok=True)
    unknown = {im["name"] for im in src.get("images", [])} - set(k["images"]) - BOARDS - UNUSED
    if unknown:
        raise SystemExit(f"{kind}: pictures nobody has looked at: {sorted(unknown)}")
    write_images(out_dir, src, blob, k["images"], clean)
    world = worlds(src)
    if k.get("roll"):
        world = {i: np.diag([-1.0, -1.0, 1.0, 1.0]) @ m for i, m in world.items()}
    at = {n["name"]: i for i, n in enumerate(src["nodes"])}
    for node, material in k.get("drop", []):
        mesh = src["meshes"][src["nodes"][at[node]]["mesh"]]
        keep = [p for p in mesh["primitives"] if src["materials"][p["material"]]["name"] != material]
        if len(keep) == len(mesh["primitives"]):
            raise SystemExit(f"{kind}: {node} has no {material} to leave out")
        mesh["primitives"] = keep
    used = {x for _n, _p, what in k["parts"] if isinstance(what, list) for x in what}
    left = {n for n, i in at.items() if "mesh" in src["nodes"][i]} - used - INSIDE
    if left:
        raise SystemExit(f"{kind}: parts of the export nobody has placed: {sorted(left)}")

    out = Out(src, k["images"], k["shared"], k["goes"], k.get("same", {}), "RetroXR prepare_unbranded_shells.py", k.get("paint"), True)
    # The root is node 0: Godot takes GODOT_single_root only so, and the parts are then the
    # scene root's own children.
    out.g["nodes"].append({"name": k["root"], "children": []})
    out.g["scenes"] = [{"nodes": [0]}]
    index = {"": 0}
    where = {"": np.eye(4)}
    for name, parent, what in k["parts"]:
        pose = np.eye(4)
        if what == MIDDLE:
            pos = np.concatenate([accessor(src, blob, p["attributes"]["POSITION"])
                                  for p in src["meshes"][src["nodes"][at[name]]["mesh"]]["primitives"]])
            pose[:3, 3] = (world[at[name]] @ np.append((pos.min(0) + pos.max(0)) / 2, 1.0))[:3]
        elif isinstance(what, tuple):
            pose[:3, 3] = (np.diag([-1.0, -1.0, 1.0]) if k.get("roll") else np.eye(3)) @ np.array(what)
        elif isinstance(what, str):
            pose[:3, :3] = world[at[what]][:3, :3]      # leans as that part does, about the origin
        elif name in at and not k.get("roll"):      # a plug's turn goes into its mesh: PlugExit takes no node's
            pose = world[at[name]]
        node = {"name": name, **placed(np.linalg.inv(where[parent]) @ pose)}
        if isinstance(what, list):
            back = np.linalg.inv(pose)
            node["mesh"] = joined(out, src, blob, [(at[n], back @ world[at[n]]) for n in what])
        out.g["nodes"].append(node)
        index[name] = len(out.g["nodes"]) - 1
        where[name] = pose
        out.g["nodes"][index[parent]].setdefault("children", []).append(index[name])
    out.g["extensionsUsed"] = ["GODOT_single_root"] + sorted({x for m in out.g["materials"] for x in m.get("extensions", {})})
    out.write(os.path.join(out_dir, k["file"]))


# ── the check ────────────────────────────────────────────────────────────────

def verify(kinds: list[str]) -> int:
    bad = 0

    def check(ok: bool, what: str) -> None:
        nonlocal bad
        bad += not ok
        print(("ok    " if ok else "WRONG ") + what)

    for kind in kinds:
        k = KINDS[kind]
        folder = os.path.join(ASSETS, *k["dir"].split("/"))
        g, blob = read_glb(os.path.join(folder, k["file"]))
        names = [n["name"] for n in g["nodes"]]
        tris = sum(g["accessors"][p["indices"]]["count"] // 3 for m in g["meshes"] for p in m["primitives"])
        surfaces = sum(len(m["primitives"]) for m in g["meshes"])
        check(names == [k["root"]] + [p[0] for p in k["parts"]], f"{k['file']}: {tris} triangles in {surfaces} surfaces, every part in it")
        check(not (set(names) & INSIDE), "  nothing only a clear shell shows")
        for node, material in k.get("drop", []):
            part = next(p for p, _parent, what in k["parts"] if what and node in what)
            on = [g["materials"][p["material"]]["name"]
                  for p in g["meshes"][next(n for n in g["nodes"] if n["name"] == part)["mesh"]]["primitives"]]
            check(material not in on, f"  no {material} on {part}")
        pictures = {im["name"]: im["uri"] for im in g.get("images", [])}
        check(set(pictures) == set(k["images"]), f"  its pictures are {sorted(pictures.values())}")
        check(all(os.path.exists(os.path.join(folder, f)) for f in pictures.values()), "  and are beside it")
        for name in pictures:
            for part in MARKS.get(name, []):
                check(flat(os.path.join(folder, pictures[name]), part), f"  nothing printed in {name} {part}")
        turned = bare = 0
        for m in g["meshes"]:
            for p in m["primitives"]:
                pos = accessor(g, blob, p["attributes"]["POSITION"])
                nor = accessor(g, blob, p["attributes"]["NORMAL"])
                idx = accessor(g, blob, p["indices"]).reshape(-1, 3)
                if int(idx.max()) >= len(pos):
                    check(False, f"{k['file']}: an index past its vertices")
                face = np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]])
                turned += int(((face * nor[idx].mean(1)).sum(1) < -1e-12).sum())
                mat = g["materials"][p["material"]]
                if "normalTexture" in mat:      # raised print takes one color for its edges, on purpose
                    uv = accessor(g, blob, p["attributes"]["TEXCOORD_0"])
                    e1, e2 = uv[idx[:, 1]] - uv[idx[:, 0]], uv[idx[:, 2]] - uv[idx[:, 0]]
                    flat_uv = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) < 1e-12
                    bare += int((flat_uv & (np.linalg.norm(face, axis=1) > 1e-8)).sum())
        check(turned == 0, f"  every triangle faces the way its normals do ({turned} do not)")
        check(bare == 0, f"  every grained triangle has a place on the grain ({bare} do not)")
    # The control: the same test must see print where there is some.
    if "ps1_console" in kinds:
        check(not flat(os.path.join(ASSETS, "consoles", "playstation", "ps1_console_decals.png"), (0.23, 0.005, 0.40, 0.053)),
              "the test does see MODEL NO.")
    if "nes_console" in kinds:
        check(not flat(os.path.join(ASSETS, "consoles", "nes", "nes_console_underside.png"), (0.04, 0.63, 0.45, 0.70)),
              "the test does see the model number")
    if "dreamcast_console" in kinds:
        check(not flat(os.path.join(ASSETS, "consoles", "dreamcast", "dreamcast_console_label.png"), (0.03, 0.28, 0.6, 0.36)),
              "the test does see CAUTION")
    if "a2600_paddle" in kinds:
        check(not flat(os.path.join(ASSETS, "controllers", "atari_2600", "atari_2600_cx30_label.png"), (0.08, 0.42, 0.53, 0.8)),
              "the test does see the word on the paddle")
    return bad


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", default=os.path.join(os.path.expanduser("~"), "retroxr-models"))
    ap.add_argument("--only", choices=sorted(KINDS), action="append")
    ap.add_argument("--verify", action="store_true", help="only check what is there")
    a = ap.parse_args()
    kinds = a.only or list(KINDS)
    if not a.verify:
        for kind in kinds:
            make(kind, a.src)
    return 1 if verify(kinds) else 0


if __name__ == "__main__":
    sys.exit(main())

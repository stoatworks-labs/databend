#pragma once

#include "Model.h"
#include "PassBuffer.h"
#include "StateBuffer.h"

#include <FFGLSDK.h>

#include <cstdint>
#include <string>

// After FFGLSDK.h, which is where FFUInt32 comes from.
#include "StoatworksAboutParams.h"

/**
	Databend -- the raster as a PCM stream through audio effects, as an
	FFGL effect.

	**The one idea.** Databending is opening a picture in an audio editor
	and running audio effects on it. The editor sees one long stream of
	samples in the order the file lays them out, and a delay-line effect on
	that stream does not know where the lines are: an echo of D = kL + m
	samples comes back k lines down and m samples across, with feedback the
	echoes march down the picture on a slant, a flanger is a comb across the
	scanlines, a phaser smears the picture rightwards keeping its energy, a
	pitch shifter stretches the scan inside each grain and skips or repeats
	at the seams -- and the file's layout and sample format are part of the
	mechanism: an interleaved delay that is not a multiple of three comes
	back in the wrong colour, and an 8-bit file wraps past full scale.

	**Seven passes over two R32F stream buffers.** The stream pass lays the
	picture out as the file; echo, flanger, phaser and pitch each read one
	buffer and write the other (a bypassed effect is skipped, not copied);
	the display exports the last buffer to the Format and puts it back on
	the picture. The phaser is a windowed restart with a proved bound, run
	once per chunk boundary into a state buffer and continued from there;
	the echo is a finite sum truncated below one code. Nothing carries across
	frames but a frame counter for the LFOs' phase, so a resize cannot
	lose anything; the counter steps once per instant the host draws, not
	once per draw. See AGENTS.md.
*/
class Databend : public CFFGLPlugin
{
public:
	Databend();

	//CFFGLPlugin
	FFResult InitGL( const FFGLViewportStruct* vp ) override;
	FFResult ProcessOpenGL( ProcessOpenGLStruct* pGL ) override;
	FFResult DeInitGL() override;

	FFResult SetFloatParameter( unsigned int index, float value ) override;
	float GetFloatParameter( unsigned int index ) override;

	/// Read only to tell a repeated draw of one instant from a new frame.
	FFResult SetTime( double time ) override;

	char* GetTextParameter( unsigned int index ) override;

	/// Declared only so the About line can accept its own default.
	/// instantiateGL pushes every declared default back through the setters
	/// and deletes the whole instance if one fails, and CFFGLPlugin's
	/// SetTextParameter is a stub that returns exactly that failure.
	FFResult SetTextParameter( unsigned int index, const char* value ) override;

	//--- test hooks. Read by dbtest; the plugin's own operation never uses
	//--- them, and the perturbation is always 0 outside the harness.

	/// Negative-control hooks, a bitmask of `model::Perturb`.
	void SetPerturbForTest( int bits )
	{
		perturb = bits;
	}

	/// The frame counter the next new instant will phase the LFOs with.
	uint32_t FrameIndexForTest() const
	{
		return frameIndex;
	}

	/// Whether the last ProcessOpenGL was a repeat of the instant before it
	/// (drawn with that instant's frame, the counter not moved).
	bool RepeatedForTest() const
	{
		return repeated;
	}

	/// What the last ProcessOpenGL chose: the stream's geometry, the echo's
	/// tap count and the phaser's window, so the harness can print the
	/// settings it is holding the picture to.
	struct Chosen
	{
		databendfx::model::Geometry geometry;
		int echoTaps     = 0;
		int phaserWindow = 0;
		int lfoPeriodF   = 0;
		int lfoPeriodP   = 0;
		int lfoOffsetF   = 0;
		int lfoOffsetP   = 0;
	};
	const Chosen& ChosenForTest() const
	{
		return chosen;
	}

	/// Everything the operator can reach, in the order Resolume shows them.
	enum ParamID : FFUInt32
	{
		//Stream
		PT_LAYOUT,
		PT_PADDING,
		PT_DIRECTION,
		PT_FORMAT,
		PT_OVERFLOW,

		//Echo
		PT_ECHO_ON,
		PT_DELAY_LINES,
		PT_DELAY_SAMPLES,
		PT_FEEDBACK,
		PT_ECHO_MIX,

		//Flanger
		PT_FLANGER_ON,
		PT_BASE_DELAY,
		PT_DEPTH,
		PT_RATE,
		PT_FLANGER_MIX,

		//Phaser
		PT_PHASER_ON,
		PT_STAGES,
		PT_PHASER_RATE,
		PT_PHASER_DEPTH,
		PT_PHASER_MIX,

		//Pitch
		PT_PITCH_ON,
		PT_RATIO,
		PT_GRAIN,
		PT_PITCH_MIX,

		//Output
		PT_MIX,

		//About. FFGL has no window, so the name, the version and the links are
		//parameters the host draws. Last, so no saved composition's ids shift.
		PT_ABOUT_FIRST,
		PT_COUNT = PT_ABOUT_FIRST + stoatworks::about::kParamCount
	};

private:
	ffglex::FFGLShader streamShader;
	ffglex::FFGLShader echoShader;
	ffglex::FFGLShader flangerShader;
	ffglex::FFGLShader phaserStateShader;
	ffglex::FFGLShader phaserShader;
	ffglex::FFGLShader pitchShader;
	ffglex::FFGLShader displayShader;
	ffglex::FFGLScreenQuad quad;

	databendfx::PassBuffer streams[ 2 ];///< the stream, ping-ponged between effects
	databendfx::StateBuffer states;     ///< the cascade's state at every chunk boundary

	uint32_t frameIndex = 0;///< phases the LFOs; the only state across frames

	/// The frame this draw phases the LFOs with: the next one for a new
	/// instant, the last one again for a repeat.
	uint32_t NextFrame();

	//--- Repeated draws. Resolume draws one instant two or more times
	//--- (preview, output, thumbnails), SetTime repeating the same time; a
	//--- counter stepped per CALL ran the LFOs fast by however many monitors
	//--- showed the layer, and the preview and the output showed different
	//--- phases. Only a host time that moved makes a new frame. The time is
	//--- never used as a time, only compared with the last, so its unit
	//--- (Resolume's milliseconds, a harness's seconds) does not matter: a
	//--- real frame moves either by far more than kRepeatSeconds.

	/// Closer together than this is the same instant drawn again: 2000 fps in
	/// seconds, and a host repeating an instant hands over the same time anyway.
	static constexpr double kRepeatSeconds = 0.0005;
	/// More repeats in a row than any host draws one instant for: past this
	/// the clock is stopped and the next draw counts as a frame.
	static constexpr int kMaxRepeats = 8;

	double hostTimeNow  = 0.0;  ///< what the host last handed SetTime
	bool hostTimeSeen   = false;///< CFFGLPlugin's hostTime is uninitialised until SetTime lands
	double lastHostTime = 0.0;  ///< the host time of the last frame that counted
	bool haveLastTime   = false;
	int repeatRun       = 0;    ///< repeats in a row, so a stopped clock is told from a repeat
	uint32_t lastFrame  = 0;    ///< the frame the last counted draw used
	bool repeated       = false;

	int perturb = 0;
	Chosen chosen;

	/// Zero-initialised: the About block's ids are never stored to.
	float params[ PT_COUNT ] = {};

	/// GetTextParameter hands the host a bare pointer, so the string has to
	/// outlive the call.
	std::string aboutText;
};

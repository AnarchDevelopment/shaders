#include "ShaderConstants.fxh"

struct VS_Input {
	float3 position : POSITION;
	float4 color : COLOR;

	#ifdef INSTANCEDSTEREO
		uint instanceID : SV_InstanceID;
	#endif
};


struct PS_Input {
	float4 position : SV_Position;
	float4 color : COLOR;

	#ifdef INSTANCEDSTEREO
	uint instanceID : SV_InstanceID;
	#endif
};

static const float fogNear = 0.9;

static const float3 inverseLightDirection = float3( 0.62, 0.78, 0.0 );
static const float ambient = 0.7;

void main( in VS_Input VSInput, out PS_Input PSInput ) {
	#ifdef INSTANCEDSTEREO
		int i = VSInput.instanceID;
		PSInput.position = mul( WORLDVIEWPROJ_STEREO[i], float4( VSInput.position, 1 ) );
		PSInput.instanceID = i;
		float3 worldPos = mul(WORLD_STEREO, float4(VSInput.position, 1));
	#else
		PSInput.position = mul(WORLDVIEWPROJ, float4(VSInput.position, 1));
		float3 worldPos = mul(WORLD, float4(VSInput.position, 1));
	#endif

	PSInput.color = VSInput.color * CURRENT_COLOR;

    float depth = length(worldPos) / RENDER_DISTANCE * 1.5;
    float fog = max(depth - fogNear, 0.0002);

	float3 WindShift = worldPos + VIEW_POS.xyz;
	//float3 WindShift = VSInput.position.xyz;

    float sonic = 0.80 - FOG_CONTROL.x;
    PSInput.color.a += sonic;
	PSInput.color.a *= 0.9 - fog;
    PSInput.color.rgb *= FOG_CONTROL.x;

	float cloudMapping1 = 0.3 * sin(TIME * 0.005 + WindShift.x / 2.1 + WindShift.x / 1.7 - WindShift.y / 12.0);
	float cloudMapping2 = 0.7 * cos(TIME * 0.017 + WindShift.z / 5.1 - WindShift.x / 0.5 + WindShift.y / 3.2);
	float cloudMapping3 = 0.5 * sin(TIME * 0.021 + WindShift.z / 4.4 - WindShift.y / 11.3 + WindShift.z / 6.6);

	float cloudMap = cloudMapping1 + cloudMapping2 + cloudMapping3;

    PSInput.color.a += (cloudMap * 0.85);
	PSInput.color.a *= 0.9;	
    PSInput.color.rgb -= (cloudMap * 0.0000009);
    PSInput.color.rgb *= 3.0 * FOG_COLOR.rgb;

	PSInput.position.y += cloudMap * 3.2;
}
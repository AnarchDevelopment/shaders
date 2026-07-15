#include "ShaderConstants.fxh"

struct VS_Input {
	float3 position : POSITION;
	float4 color : COLOR;
	float2 uv0 : TEXCOORD_0;
	float2 uv1 : TEXCOORD_1;

	#ifdef INSTANCEDSTEREO
		uint instanceID : SV_InstanceID;
	#endif
};

struct PS_Input {
	float4 position : SV_Position;
	float3 screenPos : SPOS;
	float far : FAR;

	#ifndef BYPASS_PIXEL_SHADER
		lpfloat4 color : COLOR;
		snorm float2 uv0 : TEXCOORD_0_FB_MSAA;
		snorm float2 uv1 : TEXCOORD_1_FB_MSAA;
	#endif

	#ifdef NEAR_WATER
		float cameraDist : TEXCOORD_2;
	#endif

	#ifdef FOG
		float4 fogColor : FOG_COLOR;
	#endif

	#ifdef INSTANCEDSTEREO
		uint instanceID : SV_InstanceID;
	#endif
};

static const float3 UNIT_Y = float3(0, 1, 0);
static const float DIST_DESATURATION = 56.0 / 255.0; //WARNING this value is also hardcoded in the water color, don't change

void main(in VS_Input VSInput, out PS_Input PSInput) {

	#ifndef BYPASS_PIXEL_SHADER
		PSInput.uv0 = VSInput.uv0;
		PSInput.uv1 = VSInput.uv1;
		PSInput.color = VSInput.color;
	#endif

	#ifdef AS_ENTITY_RENDERER
		#ifdef INSTANCEDSTEREO
			int i = VSInput.instanceID;
			PSInput.position = mul(WORLDVIEWPROJ_STEREO[i], float4(VSInput.position, 1));
			PSInput.instanceID = i;
		#else
			PSInput.position = mul(WORLDVIEWPROJ, float4(VSInput.position, 1));
		#endif
			float3 worldPos = PSInput.position;
	#else
		float3 worldPos = (VSInput.position.xyz * CHUNK_ORIGIN_AND_SCALE.w) + CHUNK_ORIGIN_AND_SCALE.xyz;

		#ifdef INSTANCEDSTEREO
			int i = VSInput.instanceID;
	
			PSInput.position = mul(WORLDVIEW_STEREO[i], float4(worldPos, 1 ));
			PSInput.position = mul(PROJ_STEREO[i], PSInput.position);
	
			PSInput.instanceID = i;
		#else
			PSInput.position = mul(WORLDVIEW, float4( worldPos, 1 ));
			PSInput.position = mul(PROJ, PSInput.position);
		#endif

		PSInput.screenPos.xy = PSInput.position.xy / (PSInput.position.z + 1.0);
		PSInput.screenPos.z = PSInput.position.z;

		PSInput.far = PSInput.position.z / (RENDER_DISTANCE + 0.2);
	#endif

	///// find distance from the camera
	#if defined(FOG) || defined(NEAR_WATER)
		#ifdef FANCY
			float3 relPos = -worldPos;
			float cameraDepth = length(relPos);

			#ifdef NEAR_WATER
				PSInput.cameraDist = cameraDepth / FAR_CHUNKS_DISTANCE;
			#endif
		#else
			float cameraDepth = PSInput.position.z;

			#ifdef NEAR_WATER
				float3 relPos = -worldPos;
				float cameraDist = length(relPos);
				PSInput.cameraDist = cameraDist / FAR_CHUNKS_DISTANCE;
			#endif
		#endif
	#endif

	///// waving water and leaves
	#ifdef FANCY //Renders if the fancy graphic is turn on
		#ifndef BYPASS_PIXEL_SHADER
			//Water Waving
			#ifdef NEAR_WATER
				//Main
				float3 Wave = worldPos + VIEW_POS.xyz;

				//Function
				float Wave1 = 1.1 * sin(TIME * 2.752 + Wave.x / 2.1 + Wave.z / 1.5 + Wave.y + Wave.x + Wave.z) * sin(Wave.x) * -0.11;
				float Wave2	= 0.9 * sin(TIME * 0.872 + Wave.y / 0.45 + Wave.x / 1.1 + Wave.z) * sin(Wave.x) * -0.12;
				float WaveMain = Wave1 + Wave2;

				//Output
				PSInput.position.y += WaveMain;
			#endif
		#endif

		//Leaves Waving
		#ifdef LOW_PRECISION
			//Main
			float3 Wind = worldPos.xyz + VIEW_POS.xyz;

			//function
			float Blown1 = 0.25 * sin(TIME * 2.02 + Wind.x / 1.2 + Wind.y) * sin(Wind.x + Wind.z) * -0.22;
			float Blown2 = 0.38 * sin(TIME * 0.25 + Wind.z + Wind.x) * sin(Wind.y + Wind.y - Wind.x) * -0.13;
			float Blown = Blown1 + Blown2;

			#ifdef ALPHA_TEST
				//Output
				if((PSInput.color.g > PSInput.color.r) || (PSInput.color.b > PSInput.color.g)) {
					PSInput.position.x += Blown;
				}
			#endif
		#endif
	#endif

	///// apply fog
	#ifdef FOG
		float len = cameraDepth / (RENDER_DISTANCE / 1.25);

		#ifdef ALLOW_FADE
			len += CURRENT_COLOR.r;
		#endif

		PSInput.fogColor.rgb = FOG_COLOR.rgb;
		PSInput.fogColor.a = clamp((len - FOG_CONTROL.x) / (FOG_CONTROL.y - FOG_CONTROL.x), 0.0, 0.8);
	#endif

	///// water magic
	#ifdef NEAR_WATER
		#ifdef FANCY  /////enhance water
			float F = dot(normalize(relPos), UNIT_Y);
			F = 1.0 - max(F, 0.1);
			F = 1.0 - lerp(F*F*F*F, 1.0, float(min(1.0, cameraDepth / FAR_CHUNKS_DISTANCE)));

			PSInput.color.rg -= float2(float(F * DIST_DESATURATION).xx);

			float4 depthColor = float4(PSInput.color.rgb * 0.5, 1.0);
			float4 traspColor = float4(PSInput.color.rgb * 0.45, 0.8);
			float4 surfColor = float4(PSInput.color.rgb, 1.0) + Wave1 - Wave2;

			float4 waterBaseRen = lerp(traspColor, depthColor, F);
			float4 waterSurfRen = lerp(depthColor, traspColor, PSInput.color.a);

			float4 nearColor = fmod(max(waterBaseRen, waterSurfRen), pow(waterSurfRen, waterBaseRen));
			PSInput.color = lerp(surfColor, nearColor, F);
		#else
			PSInput.color.a = PSInput.position.z / FAR_CHUNKS_DISTANCE + 0.5;
		#endif //FANCY
	#endif
}
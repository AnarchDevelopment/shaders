#include "ShaderConstants.fxh"
#include "util.fxh"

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
};

struct PS_Output {
	float4 color : SV_Target;
};

/*=====TONE_MAPPING=====*/
	#define ToneMap

	float Uncharted2Film(float x) {
		float A = 0.22;
		float B = 0.3;
		float C = 0.15 * 1.8;
		float D = 0.4 * 1.3;
		float E = 0.05 * 1.7;
		float F = 0.3;

		return ((x * (A * x + C * B) + D * E) / (x * (A * x + B) + D * F)) - E / F;
	};

	float3 toneMapping(float3 clr) {
		float W = 1.3 / 1.4;

		#ifdef ToneMap
			float Luma = dot(clr, float3(0.0, 0.3, 0.3));
			float3 Chroma = clr - Luma;
			clr = (Chroma * float3(2.0, 1.8, 1.4)) + Luma;

			clr = float3(Uncharted2Film(clr.r), Uncharted2Film(clr.g), Uncharted2Film(clr.b)) / Uncharted2Film(W);
		#endif

		return clr;
	};
/*=====END_OF_TONE_MAPPING=====*/

void main( in PS_Input PSInput, out PS_Output PSOutput ) {
	#ifdef BYPASS_PIXEL_SHADER
	    PSOutput.color = float4(0.0f, 0.0f, 0.0f, 0.0f);
 	   return;
	#else

		#if !defined(TEXEL_AA) || !defined(TEXEL_AA_FEATURE) || (VERSION < 0xa000 /*D3D_FEATURE_LEVEL_10_0*/) 
			float4 diffuse = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0);
		#else
			float4 diffuse = texture2D_AA(TEXTURE_0, TextureSampler0, PSInput.uv0 );
		#endif

		/*=====VIGNETTE=====*/
			#ifdef FANCY
				//Main
				float screenPosParam = length(PSInput.screenPos.xy);
				float Vignette = max(0.0, max(0.0, screenPosParam * 2.5) - 0.5);
				float Vig1 = 1.00 - Vignette;
				float Vig2 = 1.05 - Vignette;
				float Vig3 = 1.10 - Vignette;
				float Vig4 = 1.20 - Vignette;

				//Function
				float4 dofBlur_a1 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 + 0.0001 * (1.-Vig1));
				float4 dofBlur_b1 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 + 0.0002 * (1.-Vig2));
				float4 dofBlur_c1 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 + 0.0003 * (1.-Vig3));
				float4 dofBlur_d1 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 + 0.0004 * (1.-Vig4));

				float4 dofBlur_a2 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 - 0.0001 * (1.-Vig1));
				float4 dofBlur_b2 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 - 0.0002 * (1.-Vig2));
				float4 dofBlur_c2 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 - 0.0003 * (1.-Vig3));
				float4 dofBlur_d2 = TEXTURE_0.Sample(TextureSampler0, PSInput.uv0 - 0.0004 * (1.-Vig4));

				//Output
				diffuse += dofBlur_a1 + dofBlur_b1 + dofBlur_c1 + dofBlur_d1 + dofBlur_a2 + dofBlur_b2 + dofBlur_c2 + dofBlur_d2;
				diffuse += dofBlur_a1 + dofBlur_b1 + dofBlur_c1 + dofBlur_d1;
				diffuse /= 11.7;
				diffuse.rgb *= 1.0 - max(0.0, max(0.0, screenPosParam) - 0.5);
			#endif
		/*=====END_OF_VIGNETTE=====*/

		/*=====TORCH=====*/
			//Main
			float3 torchLight = float3(1.0, 0.4, 0.2);

			//Output
			diffuse.rgb += torchLight * max(dot(0.5, PSInput.uv1.r - 0.5), 0.0);
		/*=====END_OF_TORCH=====*/

		/*=====SHADOW=====*/
			//Main
			float worldShadow = 0.0;
			float blockShadow = PSInput.color.w;
			float nolight = (1.0 - PSInput.uv1.r);

			//Shadow Function
			float SBase = 0.900;
			float SLine = 5.0;

			//Color
			float3 shadowColor = float3(0.0, 0.0, 0.0);
			float toneSat = 1.0;

			//Function
			#ifdef FANCY //Advance Shadow
				if((PSInput.uv1.g < (SBase - 0.001 * SLine)) || (blockShadow < (SBase - 0.001 * SLine))) {worldShadow = 0.03;};
				if((PSInput.uv1.g < (SBase - 0.002 * SLine)) || (blockShadow < (SBase - 0.002 * SLine))) {worldShadow = 0.06;};
				if((PSInput.uv1.g < (SBase - 0.003 * SLine)) || (blockShadow < (SBase - 0.003 * SLine))) {worldShadow = 0.09;};
				if((PSInput.uv1.g < (SBase - 0.004 * SLine)) || (blockShadow < (SBase - 0.004 * SLine))) {worldShadow = 0.12;};
				if((PSInput.uv1.g < (SBase - 0.005 * SLine)) || (blockShadow < (SBase - 0.005 * SLine))) {worldShadow = 0.15;};
				if((PSInput.uv1.g < (SBase - 0.006 * SLine)) || (blockShadow < (SBase - 0.006 * SLine))) {worldShadow = 0.18;};
				if((PSInput.uv1.g < (SBase - 0.007 * SLine)) || (blockShadow < (SBase - 0.007 * SLine))) {worldShadow = 0.21;};
				if((PSInput.uv1.g < (SBase - 0.008 * SLine)) || (blockShadow < (SBase - 0.008 * SLine))) {worldShadow = 0.24;};
				if((PSInput.uv1.g < (SBase - 0.009 * SLine)) || (blockShadow < (SBase - 0.009 * SLine))) {worldShadow = 0.27;};
			#else //Basic Shadow
				if(PSInput.uv1.g < 0.9) {worldShadow = 0.3;};
			#endif

			//Output
			diffuse.rgb = lerp(diffuse.rgb, min(shadowColor, toneSat), worldShadow * nolight);
		/*=====END_OF_SHADOW=====*/

		#ifdef SEASONS_FAR
			diffuse.a = 1.0f;
			PSInput.color.b = 1.0f;
		#endif

		#ifdef ALPHA_TEST
		//If we know that all the verts in a triangle will have the same alpha, we should cull there first.
			#ifdef ALPHA_TO_COVERAGE
				float alphaThreshold = .05f;
			#else
				float alphaThreshold = .5f;
			#endif

			if(diffuse.a < alphaThreshold)
				discard;
		#endif

		#if !defined(ALWAYS_LIT)
			diffuse = diffuse * TEXTURE_1.Sample(TextureSampler1, PSInput.uv1);
		#endif

		#ifndef SEASONS

		#if !defined(ALPHA_TEST) && !defined(BLEND)
			diffuse.a = PSInput.color.a;
		#elif defined(BLEND)
			#ifdef NEAR_WATER	
				diffuse.a *= PSInput.color.a;

				float alphaFadeOut = saturate(PSInput.cameraDist.x);
				diffuse.a = lerp(diffuse.a, 1.0f, alphaFadeOut);
			#endif
		#endif

		diffuse.rgb *= PSInput.color.rgb;

		#else
			float2 uv = PSInput.color.xy;
			diffuse.rgb *= lerp(1.0f, TEXTURE_2.Sample(TextureSampler2, uv).rgb*2.0f, PSInput.color.b);
			diffuse.rgb *= PSInput.color.aaa;
			diffuse.a = 1.0f;
		#endif

		#ifdef FOG
			diffuse.rgb = lerp( diffuse.rgb, PSInput.fogColor.rgb, PSInput.fogColor.a );
		#endif
		#ifdef FANCY
			diffuse.rgb = lerp(diffuse.rgb, FOG_COLOR.rgb, PSInput.far);
		#endif
		
		diffuse.rgb = toneMapping(diffuse.rgb);
		PSOutput.color = diffuse;

		#ifdef VR_MODE
			// On Rift, the transition from 0 brightness to the lowest 8 bit value is abrupt, so clamp to 
			// the lowest 8 bit value.
			PSOutput.color = max(PSOutput.color, 1 / 255.0f);
		#endif

	#endif // BYPASS_PIXEL_SHADER
}
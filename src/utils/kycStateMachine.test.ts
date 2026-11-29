import test from 'node:test';
import assert from 'node:assert/strict';
import {
  analyzeImageQualityMetrics,
  createInitialKycState,
  getKycStepperMeta,
  kycReducer,
  type CapturedPhotoAsset,
} from './kycStateMachine';

const mockPhoto = (label: string): CapturedPhotoAsset => ({
  dataUrl: `data:image/jpeg;base64,${label}`,
  capturedAtMs: 1700000000000,
  qualityWarningFa: null,
  avgLuma: 145,
  sharpnessScore: 34,
});

test('Pre-KYC briefing screen requires ACKNOWLEDGE_BRIEFING before entering roadmap steps', () => {
  let state = createInitialKycState();
  assert.equal(state.step, 'intro');
  assert.equal(state.briefingAcknowledged, false);

  state = kycReducer(state, { type: 'ACKNOWLEDGE_BRIEFING' });
  assert.equal(state.step, 'intro');
  assert.equal(state.briefingAcknowledged, true);

  state = kycReducer(state, { type: 'RETURN_TO_BRIEFING' });
  assert.equal(state.briefingAcknowledged, false);
});

test('Full e-Tazkira 8-stage KYC happy path progresses cleanly through all 4 stepper phases', () => {
  let state = createInitialKycState();
  assert.equal(state.step, 'intro');
  assert.equal(getKycStepperMeta(state.step, state.docType).totalSteps, 4);

  // Stage 0 -> Stage 1 (Camera priming)
  state = kycReducer(state, { type: 'START_FLOW' });
  assert.equal(state.step, 'camera_permission');
  assert.equal(state.briefingAcknowledged, true);

  // Stage 1 -> Stage 2 (Front ID Guide)
  state = kycReducer(state, { type: 'CAMERA_PERMISSION_GRANTED' });
  assert.equal(state.step, 'front_guide');
  assert.equal(state.cameraPermission, 'granted');

  // Stage 2 -> Stage 3 (Front Capture) -> Stage 4 (Front Review)
  state = kycReducer(state, { type: 'OPEN_CAPTURE', slot: 'front' });
  assert.equal(state.step, 'front_capture');
  state = kycReducer(state, {
    type: 'PHOTO_CAPTURED',
    slot: 'front',
    asset: mockPhoto('front-id'),
  });
  assert.equal(state.step, 'front_review');
  assert.ok(state.photos.front);

  // Confirm Front -> Stage 5 (Back ID Guide -> Capture -> Review)
  state = kycReducer(state, { type: 'CONFIRM_PHOTO', slot: 'front' });
  assert.equal(state.step, 'back_guide');
  assert.equal(getKycStepperMeta(state.step, state.docType).currentIndex, 1);

  state = kycReducer(state, { type: 'OPEN_CAPTURE', slot: 'back' });
  state = kycReducer(state, {
    type: 'PHOTO_CAPTURED',
    slot: 'back',
    asset: mockPhoto('back-id'),
  });
  assert.equal(state.step, 'back_review');

  // Confirm Back -> Stage 6 (Selfie Guide -> Capture -> Review)
  state = kycReducer(state, { type: 'CONFIRM_PHOTO', slot: 'back' });
  assert.equal(state.step, 'selfie_guide');
  assert.equal(getKycStepperMeta(state.step, state.docType).currentIndex, 2);

  state = kycReducer(state, { type: 'OPEN_CAPTURE', slot: 'selfie' });
  state = kycReducer(state, {
    type: 'PHOTO_CAPTURED',
    slot: 'selfie',
    asset: mockPhoto('selfie'),
  });
  assert.equal(state.step, 'selfie_review');

  // Confirm Selfie -> Stage 7 (Final Review & Submit)
  state = kycReducer(state, { type: 'CONFIRM_PHOTO', slot: 'selfie' });
  assert.equal(state.step, 'final_review');
  assert.equal(getKycStepperMeta(state.step, state.docType).currentIndex, 3);

  // Double-submit lock during upload
  state = kycReducer(state, { type: 'SUBMIT_START' });
  assert.equal(state.isSubmitting, true);
  assert.equal(state.uploadProgress, 12);
  const lockedState = kycReducer(state, { type: 'SUBMIT_START' });
  assert.equal(lockedState, state);

  state = kycReducer(state, { type: 'SUBMIT_PROGRESS', progress: 85 });
  assert.equal(state.uploadProgress, 85);

  // Stage 8 (Post-Submit Pending -> Verified by Support)
  state = kycReducer(state, { type: 'SUBMIT_SUCCESS' });
  assert.equal(state.step, 'post_submit');
  assert.equal(state.status, 'pending');
  assert.equal(getKycStepperMeta(state.step, state.docType).visible, false);

  state = kycReducer(state, { type: 'SET_STATUS_VERIFIED' });
  assert.equal(state.status, 'verified');
});

test('Passport selection intelligently skips Back ID stage and reduces stepper to 3 steps', () => {
  let state = createInitialKycState();
  state = kycReducer(state, { type: 'SELECT_DOC_TYPE', docType: 'passport' });
  assert.equal(state.docType, 'passport');
  assert.equal(getKycStepperMeta('front_capture', state.docType).totalSteps, 3);

  state = kycReducer(state, { type: 'CAMERA_PERMISSION_GRANTED' });
  state = kycReducer(state, { type: 'OPEN_CAPTURE', slot: 'front' });
  state = kycReducer(state, {
    type: 'PHOTO_CAPTURED',
    slot: 'front',
    asset: mockPhoto('passport-page'),
  });
  state = kycReducer(state, { type: 'CONFIRM_PHOTO', slot: 'front' });

  // Must jump directly to selfie_guide, skipping back_guide/back_capture
  assert.equal(state.step, 'selfie_guide');

  // Going back from selfie_guide on passport returns directly to front_review
  const backState = kycReducer(state, { type: 'GO_BACK' });
  assert.equal(backState.step, 'front_review');
});

test('Network failure during upload preserves all captured photos and allows clean retry', () => {
  let state = createInitialKycState();
  state = {
    ...state,
    step: 'final_review',
    cameraPermission: 'granted',
    photos: {
      front: mockPhoto('front'),
      back: mockPhoto('back'),
      selfie: mockPhoto('selfie'),
    },
  };

  state = kycReducer(state, { type: 'SUBMIT_START' });
  state = kycReducer(state, {
    type: 'SUBMIT_NETWORK_ERROR',
    errorFa: 'اتصال اینترنت قطع شد.',
  });

  assert.equal(state.isSubmitting, false);
  assert.equal(state.submitErrorFa, 'اتصال اینترنت قطع شد.');
  assert.equal(state.step, 'final_review');
  assert.ok(state.photos.front && state.photos.back && state.photos.selfie);

  // Retry succeeds
  state = kycReducer(state, { type: 'SUBMIT_START' });
  assert.equal(state.submitErrorFa, null);
  state = kycReducer(state, { type: 'SUBMIT_SUCCESS' });
  assert.equal(state.status, 'pending');
});

test('Rejected KYC allows repairing ONLY the rejected stage without repeating the entire flow', () => {
  let state = createInitialKycState();
  state = {
    ...state,
    cameraPermission: 'granted',
    photos: {
      front: mockPhoto('blurry-front'),
      back: mockPhoto('good-back'),
      selfie: mockPhoto('good-selfie'),
    },
  };

  state = kycReducer(state, {
    type: 'SET_STATUS_REJECTED',
    reasonFa: 'عکس پیشروی تذکره تار بود',
    target: 'front',
  });
  assert.equal(state.status, 'rejected');
  assert.equal(state.rejectionTarget, 'front');

  // Start repair -> goes straight to front_guide with repairTarget = 'front'
  state = kycReducer(state, { type: 'START_REPAIR_REJECTED' });
  assert.equal(state.step, 'front_guide');
  assert.equal(state.repairTarget, 'front');

  state = kycReducer(state, { type: 'OPEN_CAPTURE', slot: 'front' });
  state = kycReducer(state, {
    type: 'PHOTO_CAPTURED',
    slot: 'front',
    asset: mockPhoto('sharp-front'),
  });
  state = kycReducer(state, { type: 'CONFIRM_PHOTO', slot: 'front' });

  // Must jump straight to final_review without repeating back or selfie!
  assert.equal(state.step, 'final_review');
  assert.equal(state.repairTarget, null);
  assert.equal(state.photos.front?.dataUrl, 'data:image/jpeg;base64,sharp-front');
  assert.equal(state.photos.back?.dataUrl, 'data:image/jpeg;base64,good-back');
  assert.equal(state.photos.selfie?.dataUrl, 'data:image/jpeg;base64,good-selfie');
});

test('Camera permission denied state and client-side image quality analyzer work accurately', () => {
  let state = createInitialKycState();
  state = kycReducer(state, { type: 'START_FLOW' });
  state = kycReducer(state, { type: 'CAMERA_PERMISSION_DENIED' });
  assert.equal(state.cameraPermission, 'denied');
  assert.equal(state.step, 'camera_permission');

  state = kycReducer(state, { type: 'RETRY_CAMERA_PERMISSION' });
  assert.equal(state.cameraPermission, 'prompt');

  const darkRes = analyzeImageQualityMetrics(35, 28);
  assert.equal(darkRes.isTooDark, true);
  assert.equal(darkRes.isBlurry, false);
  assert.ok(darkRes.warningFa?.includes('تاریک'));

  const blurryRes = analyzeImageQualityMetrics(130, 8);
  assert.equal(blurryRes.isBlurry, true);
  assert.ok(blurryRes.warningFa?.includes('تار'));

  const cleanRes = analyzeImageQualityMetrics(140, 32);
  assert.equal(cleanRes.warningFa, null);
});

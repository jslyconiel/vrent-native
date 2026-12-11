const {
  auth,
  db,
} = require('../config/firebase.cjs');

async function authenticate(
  req,
  res,
  next
) {
  try {
    const header =
      req.headers.authorization || '';

    if (!header.startsWith('Bearer ')) {
      return res.status(401).json({
        success: false,
        message: 'Authentication required.',
      });
    }

    const token =
      header.substring(7).trim();

    if (!token) {
      return res.status(401).json({
        success: false,
        message: 'Missing authentication token.',
      });
    }

    const decoded =
      await auth.verifyIdToken(token, true);

    if (decoded.email_verified !== true) {
      return res.status(403).json({
        success: false,
        message: 'Email verification required.',
      });
    }

    const snapshot = await db
      .collection('users')
      .doc(decoded.uid)
      .get();

    if (!snapshot.exists) {
      return res.status(403).json({
        success: false,
        message: 'User profile not found.',
      });
    }

    const profile = snapshot.data();

    if (
      profile.uid !== decoded.uid
      || profile.isSuspended !== false
    ) {
      return res.status(403).json({
        success: false,
        message: 'Account access restricted.',
      });
    }

    req.user = {
      uid: decoded.uid,
      email: decoded.email,
      role: profile.role,
      isVerified: profile.isVerified === true,
      fullName: profile.fullName,
    };

    next();
  } catch (error) {
    console.error(
      'Authentication failed:',
      error.code || error.name
    );

    return res.status(401).json({
      success: false,
      message: 'Authentication failed.',
    });
  }
}

function requireVerifiedOwner(
  req,
  res,
  next
) {
  if (
    !req.user
    || req.user.role !== 'owner'
    || req.user.isVerified !== true
  ) {
    return res.status(403).json({
      success: false,
      message:
        'Only verified property owners can upload media.',
    });
  }

  next();
}

module.exports = {
  authenticate,
  requireVerifiedOwner,
};
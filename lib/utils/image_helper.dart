// Create a new file: lib/utils/image_helper.dart

class ImageHelper {
  static const String baseUrl = 'https://mash.lethuhambo.co.za';
  static const String defaultProfileImage = 'https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a';
  
  /// Get complete image URL from profile_image path
  static String getProfileImageUrl(dynamic imagePath) {
    if (imagePath == null || imagePath.toString().isEmpty) {
      return defaultProfileImage;
    }
    
    final imagePathStr = imagePath.toString();
    
    // If already a full URL, return as is
    if (imagePathStr.startsWith('http://') || imagePathStr.startsWith('https://')) {
      // Check if it's missing the storage/ prefix
      if (imagePathStr.contains('$baseUrl/profiles/') || 
          imagePathStr.contains('$baseUrl/covers/')) {
        return imagePathStr.replaceFirst(
          '$baseUrl/',
          '$baseUrl/storage/'
        );
      }
      return imagePathStr;
    }
    
    // Remove leading slash if present
    String cleanPath = imagePathStr;
    if (cleanPath.startsWith('/')) {
      cleanPath = cleanPath.substring(1);
    }
    
    // Add 'storage/' prefix if not present
    if (!cleanPath.startsWith('storage/')) {
      cleanPath = 'storage/$cleanPath';
    }
    
    return '$baseUrl/$cleanPath';
  }
  
  /// Get complete cover image URL
  static String? getCoverImageUrl(dynamic imagePath) {
    if (imagePath == null || imagePath.toString().isEmpty) {
      return null;
    }
    
    return getProfileImageUrl(imagePath);
  }
  
  /// Get complete media URL (for posts)
  static String getMediaUrl(dynamic mediaPath) {
    if (mediaPath == null || mediaPath.toString().isEmpty) {
      return '';
    }
    
    final mediaPathStr = mediaPath.toString();
    
    // If already a full URL, return as is
    if (mediaPathStr.startsWith('http://') || mediaPathStr.startsWith('https://')) {
      return mediaPathStr;
    }
    
    // Remove leading slash if present
    String cleanPath = mediaPathStr;
    if (cleanPath.startsWith('/')) {
      cleanPath = cleanPath.substring(1);
    }
    
    // Add 'storage/' prefix if not present
    if (!cleanPath.startsWith('storage/')) {
      cleanPath = 'storage/$cleanPath';
    }
    
    return '$baseUrl/$cleanPath';
  }
}
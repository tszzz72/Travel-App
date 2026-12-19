import Foundation

enum CuratedPlacesData {
    static let featuredCities: [String] = [
        "All Cities", "Da Nang", "Tokyo", "Kyoto", "Seoul", "Hong Kong", "London", "Paris"
    ]

    static let places: [RecommendedPlace] = [
        // MARK: - Da Nang, Vietnam
        RecommendedPlace(
            name: "Bánh Xèo Bà Dưỡng",
            city: "Da Nang",
            neighborhood: "Hai Chau (Hoang Dieu Alley)",
            category: .food,
            rating: 4.8,
            reviewCount: 4620,
            baseMatchScore: 99,
            priceLevel: .budget,
            summary: "Legendary local alley eatery serving crispy sizzling turmeric crepes (bánh xèo) and lemongrass pork skewers with signature peanut dipping sauce.",
            insiderTip: "Walk all the way to the end of alley K280/23 Hoang Dieu (ignore copycat stalls near the main road) and wrap crepes in rice paper with fresh herbs.",
            bestTimeToVisit: "5:30 PM Early Dinner",
            suggestedDurationMinutes: 60,
            tags: ["Local Legend", "Must-Eat", "Crispy Crepes"],
            latitude: 16.0583,
            longitude: 108.2175,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1582878826629-29b7ad1cdc43?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Marble Mountains & Huyen Khong Cave",
            city: "Da Nang",
            neighborhood: "Ngu Hanh Son",
            category: .culture,
            rating: 4.8,
            reviewCount: 7350,
            baseMatchScore: 98,
            priceLevel: .budget,
            summary: "Five dramatic marble and limestone hills filled with sunbeam-lit cave pagodas, Buddhist sanctuaries, and sweeping ocean viewpoints.",
            insiderTip: "Visit at 8:00 AM before midday heat—sunbeams stream straight through the ceiling opening of Huyen Khong Cave between 9:30 and 10:30 AM.",
            bestTimeToVisit: "8:00 AM – 10:30 AM",
            suggestedDurationMinutes: 120,
            tags: ["Cave Pagoda", "Panoramic View", "Heritage"],
            latitude: 16.0034,
            longitude: 108.2634,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1559592413-7cec4d0cae2b?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "My Khe Beach Sunrise Coast",
            city: "Da Nang",
            neighborhood: "Son Tra / Phuoc My",
            category: .nature,
            rating: 4.9,
            reviewCount: 5840,
            baseMatchScore: 98,
            priceLevel: .budget,
            summary: " sweeping 10km palm-lined white-sand beach famous for gentle warm waves, round bamboo basket boats, and golden sunrises over Son Tra.",
            insiderTip: "Arrive at 5:45 AM near Pham Van Dong beach park to watch local fishermen haul in nets with traditional round thúng basket boats.",
            bestTimeToVisit: "5:45 AM Sunrise or 4:30 PM",
            suggestedDurationMinutes: 90,
            tags: ["White Sand", "Sunrise", "Beach Walk"],
            latitude: 16.0617,
            longitude: 108.2464,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Lady Buddha & Son Tra Peninsula",
            city: "Da Nang",
            neighborhood: "Linh Ung Pagoda",
            category: .photoSpot,
            rating: 4.9,
            reviewCount: 6910,
            baseMatchScore: 98,
            priceLevel: .budget,
            summary: "Serene cliffside temple complex crowned by Vietnam's 67-meter white Lady Buddha overlooking turquoise bays and Da Nang's entire coastline.",
            insiderTip: "Free entry! Wear modest shoulder/knee coverage, keep snacks tucked away from wild macaques, and continue 10 mins uphill to Ban Co Peak.",
            bestTimeToVisit: "4:15 PM Golden Light",
            suggestedDurationMinutes: 75,
            tags: ["Ocean Cliff", "Iconic View", "Free Entry"],
            latitude: 16.0996,
            longitude: 108.2776,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1583417319070-4a69db38a482?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Cộng Cà Phê Han Riverfront",
            city: "Da Nang",
            neighborhood: "Bach Dang Promenade",
            category: .cafeShopping,
            rating: 4.8,
            reviewCount: 3920,
            baseMatchScore: 96,
            priceLevel: .budget,
            summary: "Atmospheric vintage-military Vietnamese roastery facing the Han River—beloved for its frosty signature Coconut Milk Coffee.",
            insiderTip: "Grab a 2nd-floor balcony seat along Bach Dang Street and order the Cà Phê Cốt Dừa (Coconut Slush Coffee).",
            bestTimeToVisit: "2:30 PM Afternoon Break",
            suggestedDurationMinutes: 50,
            tags: ["Coconut Coffee", "River View", "Local Cafe"],
            latitude: 16.0680,
            longitude: 108.2248,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Hoi An Lantern Old Town",
            city: "Da Nang",
            neighborhood: "35 min South Coast Drive",
            category: .hiddenGem,
            rating: 4.9,
            reviewCount: 11200,
            baseMatchScore: 99,
            priceLevel: .budget,
            summary: "UNESCO yellow-walled merchant town lit by thousands of glowing silk lanterns along the Thu Bon River—an essential evening trip from Da Nang.",
            insiderTip: "Head down from Da Nang at 4:00 PM (right after Marble Mountains), try Banh Mi Phuong, and watch floating river lanterns at 6:30 PM.",
            bestTimeToVisit: "4:30 PM – 8:30 PM",
            suggestedDurationMinutes: 180,
            tags: ["Lantern Night", "UNESCO", "Easy Evening Trip"],
            latitude: 15.8775,
            longitude: 108.3263,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1557750255-c76072a7aad1?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Dragon Bridge Night Show",
            city: "Da Nang",
            neighborhood: "Han River Center",
            category: .photoSpot,
            rating: 4.8,
            reviewCount: 5410,
            baseMatchScore: 95,
            priceLevel: .budget,
            summary: "Iconic 666-meter golden steel dragon bridge spanning the Han River that breathes real fire and water mist on weekend evenings.",
            insiderTip: "Fire & water show runs every Friday, Saturday & Sunday at exactly 9:00 PM—watch from Tran Hung Dao riverside promenade.",
            bestTimeToVisit: "Fri–Sun 8:45 PM",
            suggestedDurationMinutes: 45,
            tags: ["Fire Show", "Night Walk", "Landmark"],
            latitude: 16.0611,
            longitude: 108.2275,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1565967511849-76a60a516170?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Mì Quảng 1A",
            city: "Da Nang",
            neighborhood: "Hai Phong Street",
            category: .food,
            rating: 4.7,
            reviewCount: 2480,
            baseMatchScore: 96,
            priceLevel: .budget,
            summary: "Classic Da Nang breakfast & lunch institution serving authentic turmeric rice noodles with shrimp, pork, quail egg, peanuts, and crispy sesame crackers.",
            insiderTip: "Order the Mì Quảng Đặc Biệt (Special Combo) and squeeze fresh lime with crushed toasted rice crackers into the rich broth.",
            bestTimeToVisit: "9:30 AM or 12:00 PM",
            suggestedDurationMinutes: 45,
            tags: ["Da Nang Specialty", "Noodles", "Authentic"],
            latitude: 16.0718,
            longitude: 108.2194,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1555126634-323283e090fa?auto=format&fit=crop&w=900&q=80"
        ),
        // MARK: - Tokyo
        RecommendedPlace(
            name: "Yanaka Ginza Sunset Stairs",
            city: "Tokyo",
            neighborhood: "Yanaka",
            category: .hiddenGem,
            rating: 4.8,
            reviewCount: 1420,
            baseMatchScore: 98,
            priceLevel: .budget,
            summary: "Nostalgic Showa-era shopping street untouched by skyscrapers, famous for artisan croquettes and warm orange sunsets.",
            insiderTip: "Visit Yanaka Ginza 30 minutes before sunset at 'Yuyake Dandan' stairs and grab a hot menchi-katsu without the crowds.",
            bestTimeToVisit: "4:30 PM – Sunset",
            suggestedDurationMinutes: 90,
            tags: ["Old Tokyo", "Street Food", "Golden Hour"],
            latitude: 35.7277,
            longitude: 139.7657,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1540959733332-eab4deabeeaf?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Udon Shin",
            city: "Tokyo",
            neighborhood: "Yoyogi / Shinjuku",
            category: .food,
            rating: 4.9,
            reviewCount: 3890,
            baseMatchScore: 97,
            priceLevel: .moderate,
            summary: "Freshly cut, chewy handmade udon noodles served hot or chilled—famous for its silky carbonara tempura udon.",
            insiderTip: "Pull a digital queue ticket outside around 10:30 AM, then stroll nearby Meiji Shrine while waiting.",
            bestTimeToVisit: "11:00 AM Lunch",
            suggestedDurationMinutes: 60,
            tags: ["Must-Eat", "Handmade Noodles", "Local Pick"],
            latitude: 35.6859,
            longitude: 139.6980,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1618841557871-b4664fbf0cb3?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Shibuya Sky Rooftop",
            city: "Tokyo",
            neighborhood: "Shibuya",
            category: .photoSpot,
            rating: 4.9,
            reviewCount: 8250,
            baseMatchScore: 96,
            priceLevel: .moderate,
            summary: "360-degree open-air glass rooftop 229m above Shibuya Crossing with panoramic views stretching to Mount Fuji.",
            insiderTip: "Book the 40-minute pre-sunset slot 2 weeks ahead to capture daylight, sunset, and neon blue hour in one visit.",
            bestTimeToVisit: "Golden Hour",
            suggestedDurationMinutes: 90,
            tags: ["Skyline", "Iconic Photo", "Sunset View"],
            latitude: 35.6584,
            longitude: 139.7022,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Koffee Mameya",
            city: "Tokyo",
            neighborhood: "Omotesando",
            category: .cafeShopping,
            rating: 4.9,
            reviewCount: 1960,
            baseMatchScore: 95,
            priceLevel: .moderate,
            summary: "Minimalist wooden coffee omakase counter where coat-clad baristas diagnose your flavor palate from global micro-roasters.",
            insiderTip: "Tell the barista whether you prefer fruity acidity or chocolatey roast—they hand you a custom recipe card.",
            bestTimeToVisit: "10:30 AM Morning",
            suggestedDurationMinutes: 45,
            tags: ["Specialty Coffee", "Design", "Omakase"],
            latitude: 35.6669,
            longitude: 139.7118,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1495474472287-4d71bcdd2085?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Nezu Museum Bamboo Garden",
            city: "Tokyo",
            neighborhood: "Minami-Aoyama",
            category: .culture,
            rating: 4.8,
            reviewCount: 2340,
            baseMatchScore: 94,
            priceLevel: .moderate,
            summary: "Kengo Kuma-designed sanctuary blending East Asian art with a lush, winding moss and stone garden oasis.",
            insiderTip: "Have matcha at NEZUCAFÉ inside the glass pavilion overlooking the maple trees after touring the main gallery.",
            bestTimeToVisit: "10:00 AM",
            suggestedDurationMinutes: 120,
            tags: ["Architecture", "Zen Garden", "Peaceful"],
            latitude: 35.6622,
            longitude: 139.7178,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1528360983277-13d401cdc186?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Senso-ji & Asakusa Backstreets",
            city: "Tokyo",
            neighborhood: "Asakusa",
            category: .culture,
            rating: 4.8,
            reviewCount: 6490,
            baseMatchScore: 95,
            priceLevel: .budget,
            summary: "Tokyo's oldest Buddhist temple surrounded by lantern-lit pagoda courtyards, artisan melon-pan stalls, and quiet kimono lanes.",
            insiderTip: "Visit Senso-ji Temple before 9 AM to enjoy the peaceful atmosphere and get photos without the crowds.",
            bestTimeToVisit: "Before 9:00 AM",
            suggestedDurationMinutes: 90,
            tags: ["Pagoda", "Culture", "Morning Walk"],
            latitude: 35.7148,
            longitude: 139.7967,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1570459027562-4a916cc6113f?auto=format&fit=crop&w=900&q=80"
        ),

        // MARK: - Kyoto
        RecommendedPlace(
            name: "Otagi Nenbutsu-ji Temple",
            city: "Kyoto",
            neighborhood: "Arashiyama North",
            category: .hiddenGem,
            rating: 4.9,
            reviewCount: 1680,
            baseMatchScore: 99,
            priceLevel: .budget,
            summary: "Quiet hillside temple guarded by 1,200 whimsical, moss-covered stone Rakan statues, each with a unique laughing expression.",
            insiderTip: "Take a 5-minute taxi here at 8:30 AM, then walk downhill through preserved Saga-Toriimoto thatched street.",
            bestTimeToVisit: "8:30 AM Opening",
            suggestedDurationMinutes: 75,
            tags: ["Zero Crowds", "Mystical", "Photography"],
            latitude: 35.0273,
            longitude: 135.6627,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1493976040374-85c8e12f0c0e?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Gion Duck Noodles",
            city: "Kyoto",
            neighborhood: "Gion",
            category: .food,
            rating: 4.8,
            reviewCount: 1510,
            baseMatchScore: 95,
            priceLevel: .moderate,
            summary: "Tiny hidden alley ramen shop using an emoji-only menu, serving French-inspired duck ramen and berry-infused broth.",
            insiderTip: "Look for the narrow lantern alley north of Yasaka Shrine; order the Duck Tsukemen with grape sansho pepper.",
            bestTimeToVisit: "5:30 PM Dinner",
            suggestedDurationMinutes: 60,
            tags: ["Hidden Alley", "Ramen", "Unique Menu"],
            latitude: 35.0049,
            longitude: 135.7766,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1569718212165-3a8278d5f624?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Fushimi Inari Forest Trail",
            city: "Kyoto",
            neighborhood: "Fushimi",
            category: .photoSpot,
            rating: 4.9,
            reviewCount: 12400,
            baseMatchScore: 96,
            priceLevel: .budget,
            summary: "Thousands of vermilion torii gates snaking up sacred Mount Inari—crowds vanish past the Yotsutsuji viewpoint.",
            insiderTip: "Turn right onto the bamboo back-trail near Okusha shrine for serene forest torii photos without crowds.",
            bestTimeToVisit: "7:00 AM Dawn",
            suggestedDurationMinutes: 120,
            tags: ["Iconic", "Torii Gates", "Scenic Hike"],
            latitude: 34.9671,
            longitude: 135.7727,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1478436127897-769e1b3f0f36?auto=format&fit=crop&w=900&q=80"
        ),

        // MARK: - Seoul
        RecommendedPlace(
            name: "Seongsu-dong Red Brick Cafes",
            city: "Seoul",
            neighborhood: "Seongsu",
            category: .cafeShopping,
            rating: 4.8,
            reviewCount: 3120,
            baseMatchScore: 97,
            priceLevel: .moderate,
            summary: "Converted shoe-factory warehouses turned concept flagship stores, artisan salt-bread bakeries, and courtyard roasteries.",
            insiderTip: "Pick up warm salt butter bread at Jayeondo first, then browse LCDC Seoul's multi-story courtyard.",
            bestTimeToVisit: "11:00 AM – 3:00 PM",
            suggestedDurationMinutes: 150,
            tags: ["Trendy", "Bakery", "Concept Stores"],
            latitude: 37.5446,
            longitude: 127.0559,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1554118811-1e0d58224f24?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Naksan Park Fortress Walk",
            city: "Seoul",
            neighborhood: "Hyehwa / Ihwa",
            category: .photoSpot,
            rating: 4.8,
            reviewCount: 2150,
            baseMatchScore: 96,
            priceLevel: .budget,
            summary: "Illuminated ancient Joseon stone fortress wall curving over hilltop ridges with sweeping night views of Namsan Tower.",
            insiderTip: "Walk uphill from Hyehwa just after sunset and pause at the hilltop cafes peering straight over the wall.",
            bestTimeToVisit: "7:30 PM Night View",
            suggestedDurationMinutes: 90,
            tags: ["Night View", "Romantic Walk", "K-Drama Spot"],
            latitude: 37.5806,
            longitude: 127.0075,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1538485399081-7191377e8241?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Gwangjang Market Alley",
            city: "Seoul",
            neighborhood: "Jongno",
            category: .food,
            rating: 4.7,
            reviewCount: 6430,
            baseMatchScore: 95,
            priceLevel: .budget,
            summary: "Sizzling street-food paradise famous for crispy mung-bean pancakes, hand-cut knife noodles, and mayak gimbap.",
            insiderTip: "Walk deeper toward the East Gate stairs for shorter queues and hotter griddles.",
            bestTimeToVisit: "12:00 PM or 6:30 PM",
            suggestedDurationMinutes: 75,
            tags: ["Street Food", "Authentic", "Vibrant"],
            latitude: 37.5701,
            longitude: 126.9997,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1590301157890-4810ed352733?auto=format&fit=crop&w=900&q=80"
        ),

        // MARK: - Hong Kong
        RecommendedPlace(
            name: "Tai Kwun Heritage Courtyards",
            city: "Hong Kong",
            neighborhood: "Central / SoHo",
            category: .culture,
            rating: 4.8,
            reviewCount: 3420,
            baseMatchScore: 96,
            priceLevel: .budget,
            summary: "Restored 19th-century compound blended with contemporary art cubes, independent design studios, and courtyard bars.",
            insiderTip: "Take the Mid-Levels Escalator directly onto the Tai Kwun footbridge, then stay for courtyard drinks at dusk.",
            bestTimeToVisit: "4:00 PM – 7:00 PM",
            suggestedDurationMinutes: 120,
            tags: ["Heritage", "Art & Design", "SoHo"],
            latitude: 22.2813,
            longitude: 114.1540,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1536599018102-9f803c140fc1?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Braemar Hill Sunset Summit",
            city: "Hong Kong",
            neighborhood: "North Point Hills",
            category: .photoSpot,
            rating: 4.9,
            reviewCount: 1180,
            baseMatchScore: 98,
            priceLevel: .budget,
            summary: "Quick 20-minute trail revealing a dramatic, crowd-free panoramic view of Victoria Harbour and Kowloon skyline.",
            insiderTip: "Take minibus 25 to Braemar Hill Terminus; stay 20 minutes past sunset for the harbour lights.",
            bestTimeToVisit: "5:15 PM Sunset",
            suggestedDurationMinutes: 75,
            tags: ["Secret Viewpoint", "Harbour Skyline", "Easy Hike"],
            latitude: 22.2831,
            longitude: 114.1981,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1506973035872-a4ec16b8e8d9?auto=format&fit=crop&w=900&q=80"
        ),

        // MARK: - London & Paris
        RecommendedPlace(
            name: "Maltby Street Ropewalk Market",
            city: "London",
            neighborhood: "Bermondsey",
            category: .food,
            rating: 4.8,
            reviewCount: 2890,
            baseMatchScore: 97,
            priceLevel: .moderate,
            summary: "Bunting-draped weekend gourmet alley tucked beneath Victorian railway arches—intimate and beloved by locals.",
            insiderTip: "Weekend-only (Sat–Sun): try the raclette grilled cheese toasties under the brick arches.",
            bestTimeToVisit: "Saturday 11:00 AM",
            suggestedDurationMinutes: 90,
            tags: ["Weekend Market", "Local Gem", "Artisan Food"],
            latitude: 51.4996,
            longitude: -0.0757,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "St Dunstan in the East",
            city: "London",
            neighborhood: "City of London",
            category: .photoSpot,
            rating: 4.8,
            reviewCount: 4120,
            baseMatchScore: 95,
            priceLevel: .budget,
            summary: "Ivy-draped Gothic church ruins reborn as an enchanting public secret garden in the heart of London.",
            insiderTip: "Visit before 9:30 AM on weekdays for misty light streaming through the Gothic stone windows.",
            bestTimeToVisit: "9:00 AM Morning",
            suggestedDurationMinutes: 45,
            tags: ["Gothic Ruins", "Free Entry", "Photogenic"],
            latitude: 51.5097,
            longitude: -0.0824,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1513635269975-59663e0ac1ad?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Du Pain et des Idées & Canal",
            city: "Paris",
            neighborhood: "Canal Saint-Martin",
            category: .food,
            rating: 4.9,
            reviewCount: 5120,
            baseMatchScore: 98,
            priceLevel: .budget,
            summary: "1889 belle-époque bakery serving pistachio-chocolate escargot pastries beside iron footbridges and canal waters.",
            insiderTip: "Closed weekends! Visit Tuesday–Friday morning and enjoy warm pastries by the canal locks.",
            bestTimeToVisit: "9:30 AM Weekday",
            suggestedDurationMinutes: 75,
            tags: ["Best Bakery", "Parisian Life", "Scenic Walk"],
            latitude: 48.8712,
            longitude: 2.3629,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=900&q=80"
        ),
        RecommendedPlace(
            name: "Musée de la Vie Romantique",
            city: "Paris",
            neighborhood: "Nouvelle Athènes",
            category: .hiddenGem,
            rating: 4.7,
            reviewCount: 1940,
            baseMatchScore: 95,
            priceLevel: .budget,
            summary: "Green-shuttered 1830 villa tucked down a cobbled alley with a rose-filled greenhouse tearoom.",
            insiderTip: "The glasshouse garden tearoom is idyllic for afternoon tea after exploring Montmartre.",
            bestTimeToVisit: "3:00 PM Tea Time",
            suggestedDurationMinutes: 75,
            tags: ["Secret Courtyard", "Greenhouse Cafe", "Romantic"],
            latitude: 48.8811,
            longitude: 2.3333,
            source: .curated,
            imageURL: "https://images.unsplash.com/photo-1502602898657-3e91760cbb34?auto=format&fit=crop&w=900&q=80"
        )
    ]

    static func starterTrips() -> [Trip] {
        let danangPlaces = places.filter { $0.city == "Da Nang" }
        var danangStops: [ItineraryStop] = []

        if danangPlaces.count >= 6 {
            danangStops = [
                ItineraryStop(
                    place: danangPlaces[2], // My Khe Beach
                    dayNumber: 1,
                    startTime: "08:30 AM",
                    customNotes: "Morning beach walk along white sand & basket boats",
                    estimatedCost: 5,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: danangPlaces[4], // Cong Ca Phe
                    dayNumber: 1,
                    startTime: "02:00 PM",
                    customNotes: "Try the signature iced Coconut Slush Coffee by the river",
                    estimatedCost: 6,
                    isMustVisit: false
                ),
                ItineraryStop(
                    place: danangPlaces[0], // Banh Xeo Ba Duong
                    dayNumber: 1,
                    startTime: "06:00 PM",
                    customNotes: "Walk to end of Hoang Dieu alley for crispy crepes & nem lui",
                    estimatedCost: 10,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: danangPlaces[1], // Marble Mountains
                    dayNumber: 2,
                    startTime: "08:30 AM",
                    customNotes: "Catch morning sunbeams inside Huyen Khong Cave",
                    estimatedCost: 8,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: danangPlaces[5], // Hoi An Lantern Old Town
                    dayNumber: 2,
                    startTime: "04:30 PM",
                    customNotes: "Twilight lantern walk along the riverfront",
                    estimatedCost: 18,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: danangPlaces[3], // Lady Buddha Son Tra
                    dayNumber: 3,
                    startTime: "04:00 PM",
                    customNotes: "Cliffside ocean panorama before weekend Dragon Bridge show",
                    estimatedCost: 5,
                    isMustVisit: true
                )
            ]
        }

        let tokyoPlaces = places.filter { $0.city == "Tokyo" }
        var tokyoStops: [ItineraryStop] = []

        if tokyoPlaces.count >= 4 {
            tokyoStops = [
                ItineraryStop(
                    place: tokyoPlaces[3],
                    dayNumber: 1,
                    startTime: "10:00 AM",
                    customNotes: "Fruity micro-lot pour-over tasting",
                    estimatedCost: 18,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: tokyoPlaces[2],
                    dayNumber: 1,
                    startTime: "04:45 PM",
                    customNotes: "Shibuya Crossing & rooftop golden hour skyline",
                    estimatedCost: 22,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: tokyoPlaces[5],
                    dayNumber: 2,
                    startTime: "08:30 AM",
                    customNotes: "Visit Senso-ji Temple before 9 AM without crowds",
                    estimatedCost: 10,
                    isMustVisit: true
                ),
                ItineraryStop(
                    place: tokyoPlaces[1],
                    dayNumber: 2,
                    startTime: "11:30 AM",
                    customNotes: "Order Carbonara Tempura Udon",
                    estimatedCost: 16,
                    isMustVisit: true
                )
            ]
        }

        return [
            Trip(
                title: "Da Nang Coast & Local Eats",
                destinationCity: "Da Nang",
                startDate: Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date(),
                totalDays: 3,
                coverSymbol: "sun.horizon.fill",
                coverThemeHex: "obsidian",
                notes: "Beaches, cave pagodas, coconut coffee & street-food gems.",
                stops: danangStops
            ),
            Trip(
                title: "Tokyo Highlights & Hidden Gems",
                destinationCity: "Tokyo",
                startDate: Calendar.current.date(byAdding: .day, value: 21, to: Date()) ?? Date(),
                totalDays: 2,
                coverSymbol: "sparkles",
                coverThemeHex: "obsidian",
                notes: "Shibuya, Omotesando & Asakusa route.",
                stops: tokyoStops
            )
        ]
    }
}
